class_name MythosPuzzleCanvas
extends Control
## Draws whichever of the five apparatus puzzles is open, and takes mouse clicks
## on it. All puzzle state lives in MythosPuzzleScreen.

var screen: MythosPuzzleScreen = null

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _gui_input(event: InputEvent) -> void:
	if screen == null or not GameState.mythos_puzzle_open:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			screen.adjust_y(1)
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			screen.adjust_y(-1)
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)
			accept_event()

func _handle_click(pos: Vector2) -> void:
	var w := maxf(1.0, size.x)
	var h := maxf(1.0, size.y)
	match screen.active_kind:
		"zann_pipe":
			if pos.x < w * 0.56:
				var slot := clampi(int((pos.x - 24.0) / ((w * 0.52) / 5.0)), 0, 4)
				screen.zann_selected = slot
				var step := clampi(4 - int(((pos.y - 42.0) / maxf(1.0, h - 84.0)) * 5.0), 0, 4)
				screen.zann_reeds[slot] = step
				AudioEngine.play_zann_chord([step], step == screen.zann_target[slot])
				queue_redraw()
		"gilman_sextant":
			screen.adjust_x(1 if pos.x >= w * 0.5 else -1)
		"yith_scroll":
			var row := clampi(int((pos.y - 26.0) / 56.0), 0, 2)
			screen.yith_selected = row
			screen.adjust_x(1 if pos.x >= w * 0.5 else -1)
		"u29_hydrophone":
			var c := Vector2(w * 0.34, h * 0.52)
			var ang := atan2(pos.y - c.y, pos.x - c.x) + PI * 0.5
			var b_idx := posmod(int(roundf(ang / (TAU / 12.0))), 12)
			screen.hydro_bearing = b_idx
			AudioEngine.play_sfx("dial_turn", -5.0)
			queue_redraw()
		"geology_assay":
			if pos.y > h * 0.62:
				var idx := clampi(int((pos.x / w) * 3.0), 0, 2)
				screen.select_slot(idx)
			else:
				screen.trigger_aux_action()

func _draw() -> void:
	if screen == null:
		return
	var w := size.x
	var h := size.y
	var bg := Color(0.052, 0.058, 0.068, 1.0)
	if screen._shock_t > 0.0:
		bg = bg.lerp(Color(0.24, 0.06, 0.06, 1.0), screen._shock_t / 0.45)
	draw_rect(Rect2(Vector2.ZERO, size), bg, true)

	# 1931 brass vellum corner brackets
	var cc := Color(0.76, 0.62, 0.36, 0.88)
	for xs in [0.0, 1.0]:
		for ys in [0.0, 1.0]:
			var px := 6.0 if xs < 0.5 else w - 6.0
			var py := 6.0 if ys < 0.5 else h - 6.0
			var dx := 16.0 if xs < 0.5 else -16.0
			var dy := 16.0 if ys < 0.5 else -16.0
			draw_line(Vector2(px, py), Vector2(px + dx, py), cc, 2.0)
			draw_line(Vector2(px, py), Vector2(px, py + dy), cc, 2.0)

	var font := ThemeDB.fallback_font
	match screen.active_kind:
		"zann_pipe":
			_draw_zann(w, h, font)
		"gilman_sextant":
			_draw_sextant(w, h, font)
		"yith_scroll":
			_draw_yith(w, h, font)
		"u29_hydrophone":
			_draw_hydrophone(w, h, font)
		"geology_assay":
			_draw_assay(w, h, font)

func _draw_zann(w: float, h: float, font: Font) -> void:
	# Left: 5 Brass Reed Organ Sliders; Right: Live Standing-Wave Oscilloscope
	for i in range(5):
		var rx := 46.0 + float(i) * 58.0
		var sel := (i == screen.zann_selected)
		var matched := (screen.zann_reeds[i] == screen.zann_target[i])
		draw_rect(Rect2(Vector2(rx - 14.0, 36.0), Vector2(28.0, h - 72.0)), Color(0.10, 0.11, 0.13, 1.0), true)
		draw_rect(Rect2(Vector2(rx - 14.0, 36.0), Vector2(28.0, h - 72.0)), MenuStyle.COL_CYAN if sel else MenuStyle.COL_BRASS, false, 2.0 if sel else 1.2)
		# Target harmonic notch ring
		var ty := lerpf(h - 54.0, 54.0, float(screen.zann_target[i]) / 4.0)
		draw_line(Vector2(rx - 18.0, ty), Vector2(rx + 18.0, ty), Color(0.61, 0.90, 0.93, 0.72), 2.2)
		# Current brass reed collar
		var cy := lerpf(h - 54.0, 54.0, float(screen.zann_reeds[i]) / 4.0)
		var col := MenuStyle.COL_CYAN if matched else MenuStyle.COL_BRASS_HI
		draw_rect(Rect2(Vector2(rx - 12.0, cy - 8.0), Vector2(24.0, 16.0)), col, true)
		if font:
			draw_string(font, Vector2(rx - 10.0, 26.0), "[%d]%s" % [i + 1, " OK" if matched else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MenuStyle.COL_CYAN if matched else MenuStyle.COL_SNOW)

	# Right: Oscilloscope standing wave
	var ox0 := 348.0
	var ow := w - ox0 - 22.0
	var ocy := h * 0.52
	draw_rect(Rect2(Vector2(ox0, 36.0), Vector2(ow, h - 72.0)), Color(0.03, 0.04, 0.05, 1.0), true)
	draw_rect(Rect2(Vector2(ox0, 36.0), Vector2(ow, h - 72.0)), MenuStyle.COL_BRASS, false, 1.3)
	var err := 0.0
	for i in range(5):
		err += absf(float(screen.zann_reeds[i] - screen.zann_target[i]))
	var pts_t := PackedVector2Array()
	var pts_c := PackedVector2Array()
	for s in range(48):
		var u := float(s) / 47.0
		var x := ox0 + 8.0 + u * (ow - 16.0)
		var wt := sin(u * TAU * 2.5 + screen._anim_t * 3.2) * 28.0
		var wc := sin(u * TAU * (2.5 + err * 0.22) + screen._anim_t * 3.2 + err * 0.35) * (28.0 + err * 3.5)
		pts_t.append(Vector2(x, ocy + wt))
		pts_c.append(Vector2(x, ocy + wc))
	draw_polyline(pts_t, Color(0.61, 0.90, 0.93, 0.45), 2.0, true)
	draw_polyline(pts_c, MenuStyle.COL_CYAN if err < 0.05 else MenuStyle.COL_FLARE_HI, 2.2, true)
	if font:
		draw_string(font, Vector2(ox0 + 10.0, 26.0), "RESONANCE WAVE (%s)" % ("HARMONIZED" if err < 0.05 else "DISSONANT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MenuStyle.COL_CYAN if err < 0.05 else MenuStyle.COL_BRASS_HI)

func _draw_sextant(w: float, h: float, font: Font) -> void:
	var c := Vector2(w * 0.42, h * 0.54)
	var r := 92.0
	draw_arc(c, r, 0.0, TAU, 48, Color(0.72, 0.58, 0.34, 0.45), 1.5, true)
	var dm := float(screen.sextant_mirror - screen.sextant_target_m)
	var dp := float(screen.sextant_prism - screen.sextant_target_p)
	var warp := 0.34 - (absf(dm) * 0.08 + absf(dp) * 0.08)
	var verts := [
		c + Vector2(0.0, -r * 0.92),
		c + Vector2(r * 0.88 + dm * 6.0, r * 0.62),
		c + Vector2(-r * 0.88 + dp * 6.0, r * 0.62),
	]
	var matched := (screen.sextant_mirror == screen.sextant_target_m and screen.sextant_prism == screen.sextant_target_p)
	var edge_col := MenuStyle.COL_CYAN if matched else MenuStyle.COL_VIOLET
	for i in range(3):
		var p0: Vector2 = verts[i]
		var p1: Vector2 = verts[(i + 1) % 3]
		var mid := (p0 + p1) * 0.5
		var outward := (mid - c).normalized() * (r * warp)
		var curve_pts := PackedVector2Array()
		for k in range(17):
			var t := float(k) / 16.0
			var q0 := p0.lerp(mid + outward, t)
			var q1 := (mid + outward).lerp(p1, t)
			curve_pts.append(q0.lerp(q1, t))
		draw_polyline(curve_pts, edge_col, 2.6, true)
		draw_circle(p0, 4.5, MenuStyle.COL_SNOW)

	if font:
		var asum := screen.get_sextant_angle_sum()
		draw_string(font, Vector2(w - 224.0, 62.0), "4D TRIANGLE SUM:", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_BRASS_HI)
		draw_string(font, Vector2(w - 224.0, 96.0), "%d° / 225°" % asum, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, MenuStyle.COL_CYAN if matched else MenuStyle.COL_SNOW)
		draw_string(font, Vector2(w - 224.0, 134.0), "Mirror %s: %+d (Target %+d)" % [screen.ui.focus.hint("[A/D]", "[Left/Right]"), screen.sextant_mirror, screen.sextant_target_m], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_SNOW)
		draw_string(font, Vector2(w - 224.0, 158.0), "Prism  %s: %+d (Target %+d)" % [screen.ui.focus.hint("[W/S]", "[Up/Down]"), screen.sextant_prism, screen.sextant_target_p], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_SNOW)

func _draw_yith(w: float, h: float, font: Font) -> void:
	var cx := w * 0.5
	draw_line(Vector2(cx, 18.0), Vector2(cx, h - 54.0), Color(0.86, 0.75, 0.54, 0.75), 1.8)
	var all_ok := true
	for r in range(3):
		var y0 := 26.0 + float(r) * 56.0
		var sel := (r == screen.yith_selected)
		var ok := (screen.yith_offsets[r] == screen.yith_target[r])
		if not ok:
			all_ok = false
		var rect := Rect2(Vector2(28.0, y0), Vector2(w - 56.0, 44.0))
		draw_rect(rect, Color(0.08, 0.10, 0.12, 1.0), true)
		draw_rect(rect, MenuStyle.COL_CYAN if ok else (MenuStyle.COL_BRASS_HI if sel else MenuStyle.COL_BRASS), false, 2.0 if sel else 1.2)
		var delta_off := float(screen.yith_offsets[r] - screen.yith_target[r])
		var pts := PackedVector2Array()
		for i in range(45):
			var u := float(i) / 44.0
			var px := 38.0 + u * (w - 76.0)
			var phase := (u - 0.5) * TAU * 3.0 + delta_off * (TAU / 5.0)
			var py := y0 + 22.0 - cos(phase) * 12.5
			pts.append(Vector2(px, py))
		draw_polyline(pts, MenuStyle.COL_CYAN if ok else MenuStyle.COL_SNOW, 2.2, true)
		if font:
			draw_string(font, Vector2(36.0, y0 + 16.0), "STRIP %d %s" % [r + 1, "OK" if ok else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MenuStyle.COL_CYAN if ok else MenuStyle.COL_BRASS_HI)
	if font:
		var msg := "CURSIVE PLATE UNLOCKED: \"July 17, 1935 — Great Sandy Desert — W. Dyer\"" if all_ok else "Align wave crests at the brass center line to expose 1935 engraving..."
		draw_string(font, Vector2(32.0, h - 20.0), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_CYAN if all_ok else MenuStyle.COL_BRASS_HI)

func _draw_hydrophone(w: float, h: float, font: Font) -> void:
	var c := Vector2(w * 0.34, h * 0.52)
	var r := 94.0
	draw_circle(c, r, Color(0.035, 0.05, 0.06, 1.0))
	draw_arc(c, r, 0.0, TAU, 48, MenuStyle.COL_BRASS, 2.0, true)
	for i in range(12):
		var a := -PI * 0.5 + float(i) * (TAU / 12.0)
		draw_line(c + Vector2(cos(a), sin(a)) * (r - 10.0), c + Vector2(cos(a), sin(a)) * r, MenuStyle.COL_BRASS_HI, 1.6)
	var cur_a := -PI * 0.5 + float(screen.hydro_bearing) * (TAU / 12.0)
	var matched := (screen.hydro_bearing == screen.hydro_target)
	draw_line(c, c + Vector2(cos(cur_a), sin(cur_a)) * (r - 14.0), MenuStyle.COL_CYAN if matched else MenuStyle.COL_FLARE_HI, 3.0)
	draw_circle(c, 5.0, MenuStyle.COL_BRASS_HI)

	var ang_diff := mini(absi(screen.hydro_bearing - screen.hydro_target), 12 - absi(screen.hydro_bearing - screen.hydro_target))
	var sig := clampf(1.0 - float(ang_diff) / 5.0, 0.08, 1.0)
	var bx := w * 0.62
	draw_rect(Rect2(Vector2(bx, 56.0), Vector2(180.0, 18.0)), Color(0.09, 0.10, 0.12, 1.0), true)
	draw_rect(Rect2(Vector2(bx, 56.0), Vector2(180.0 * sig, 18.0)), MenuStyle.COL_CYAN if matched else MenuStyle.COL_BRASS_HI, true)
	draw_rect(Rect2(Vector2(bx, 96.0), Vector2(180.0, 18.0)), Color(0.09, 0.10, 0.12, 1.0), true)
	draw_rect(Rect2(Vector2(bx, 96.0), Vector2(180.0 * sig, 18.0)), MenuStyle.COL_CYAN if matched else MenuStyle.COL_BRASS_HI, true)
	if font:
		draw_string(font, Vector2(bx, 48.0), "PORT EAR-TUBE PHASE (%d%%)" % roundi(sig * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MenuStyle.COL_SNOW)
		draw_string(font, Vector2(bx, 90.0), "STBD EAR-TUBE PHASE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MenuStyle.COL_SNOW)
		draw_string(font, Vector2(bx, 146.0), "BEARING: %03d° %s" % [screen.hydro_bearing * 30, "[LOCKED]" if matched else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MenuStyle.COL_CYAN if matched else MenuStyle.COL_BRASS_HI)

func _draw_assay(w: float, h: float, font: Font) -> void:
	var sg_vals := ["21.4 g/cm³ (ULTRA-DENSE)", "14.8 g/cm³ (MAGNETIC)", "4.9 g/cm³ (PENTAGONAL)"]
	var streak_cols := [Color(0.32, 0.86, 0.62), Color(0.74, 0.36, 0.92), Color(0.56, 0.86, 0.94)]
	var labels := ["[1] ABYSSAL GOLD", "[2] YUGGOTH TOK'L", "[3] ELDER SOAPSTONE"]

	# Streak plate & acid reaction drop
	var plate := Rect2(Vector2(38.0, 34.0), Vector2(w - 76.0, 108.0))
	draw_rect(plate, Color(0.09, 0.095, 0.105, 1.0), true)
	draw_rect(plate, MenuStyle.COL_BRASS, false, 1.5)
	var scol: Color = streak_cols[screen.assay_target] if screen.assay_reagent_tested else Color(0.52, 0.50, 0.46)
	draw_circle(Vector2(112.0, 88.0), 28.0, scol)
	if font:
		draw_string(font, Vector2(164.0, 68.0), "SPECIFIC GRAVITY: %s" % sg_vals[screen.assay_target], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MenuStyle.COL_SNOW)
		var r_txt := "ACID REAGENT: ACTIVE — Select matching classification below!" if screen.assay_reagent_tested else "ACID REAGENT: UNTESTED — Press %s to drop HCl reagent." % screen.ui.focus.hint("[SPACE]", "[X]")
		draw_string(font, Vector2(164.0, 98.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_CYAN if screen.assay_reagent_tested else MenuStyle.COL_BRASS_HI)

	for i in range(3):
		var bw := (w - 96.0) / 3.0
		var bx := 38.0 + float(i) * (bw + 10.0)
		var sel := (i == screen.assay_selected)
		var br := Rect2(Vector2(bx, 168.0), Vector2(bw, 58.0))
		draw_rect(br, Color(0.08, 0.14, 0.16, 0.95) if sel else Color(0.07, 0.07, 0.08, 0.85), true)
		draw_rect(br, MenuStyle.COL_CYAN if sel else MenuStyle.COL_BRASS, false, 2.0 if sel else 1.2)
		if font:
			draw_string(font, Vector2(bx + 12.0, 202.0), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_CYAN if sel else MenuStyle.COL_SNOW)
