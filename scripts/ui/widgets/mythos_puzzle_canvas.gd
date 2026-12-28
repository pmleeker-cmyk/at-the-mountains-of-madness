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

# --- Layout shared by drawing and mouse clicks ---

const REED_X0 := 30.0 # left edge of the reed rack
const TRACK_TOP := 46.0
const STRIP_TOP := 24.0
const STRIP_STEP := 58.0


func _reed_slot_w() -> float:
	return (size.x * 0.50 - REED_X0) / 5.0


func _track_bottom() -> float:
	return size.y - 26.0


func _hydro_center() -> Vector2:
	return Vector2(size.x * 0.28, size.y * 0.5)


func _assay_tile(i: int) -> Rect2:
	var bw := (size.x - 56.0 - 20.0) / 3.0
	return Rect2(Vector2(28.0 + float(i) * (bw + 10.0), size.y - 96.0), Vector2(bw, 68.0))


func _handle_click(pos: Vector2) -> void:
	var w := maxf(1.0, size.x)
	var h := maxf(1.0, size.y)
	match screen.active_kind:
		"zann_pipe":
			if pos.x < w * 0.52:
				var slot := clampi(int((pos.x - REED_X0) / _reed_slot_w()), 0, 4)
				screen.zann_selected = slot
				var step := clampi(4 - int(((pos.y - TRACK_TOP) / maxf(1.0, _track_bottom() - TRACK_TOP)) * 5.0), 0, 4)
				screen.zann_reeds[slot] = step
				AudioEngine.play_zann_chord([step], step == screen.zann_target[slot])
				queue_redraw()
		"gilman_sextant":
			var tx := w * 0.56
			if pos.x >= tx and pos.y >= 156.0:
				screen.adjust_y(1 if pos.x >= tx + 47.0 else -1)
			elif pos.x >= tx and pos.y >= 110.0:
				screen.adjust_x(1 if pos.x >= tx + 47.0 else -1)
			else:
				screen.adjust_x(1 if pos.x >= w * 0.28 else -1)
		"yith_scroll":
			var row := clampi(int((pos.y - STRIP_TOP) / STRIP_STEP), 0, 2)
			screen.yith_selected = row
			screen.adjust_x(1 if pos.x >= w * 0.5 else -1)
		"u29_hydrophone":
			var c := _hydro_center()
			var ang := atan2(pos.y - c.y, pos.x - c.x) + PI * 0.5
			var b_idx := posmod(int(roundf(ang / (TAU / 12.0))), 12)
			screen.set_hydro_bearing(b_idx)
		"geology_assay":
			if pos.y > h - 104.0:
				var idx := clampi(int((pos.x / w) * 3.0), 0, 2)
				screen.select_slot(idx)
			else:
				screen.trigger_aux_action()


func _draw() -> void:
	if screen == null:
		return
	ApparatusKit.draw_well_floor(self, size, screen._shock_t / 0.45)
	ApparatusKit.draw_corner_brackets(self, size)
	match screen.active_kind:
		"zann_pipe":
			_draw_zann(size.x, size.y)
		"gilman_sextant":
			_draw_sextant(size.x, size.y)
		"yith_scroll":
			_draw_yith(size.x, size.y)
		"u29_hydrophone":
			_draw_hydrophone(size.x, size.y)
		"geology_assay":
			_draw_assay(size.x, size.y)


## A small engraved caption above a gauge.
func _caption(pos: Vector2, text: String, col: Color = MenuStyle.COL_BRASS, max_w: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ApparatusKit.draw_text(self, pos, text, MenuStyle.FS_MICRO, col, max_w, align)


## Left: five brass reed sliders. A reed's harmonic notch is engraved in
## verdigris only once the reed has locked onto it (or, at Insight 85+, from
## the start), so the reeds are tuned by ear and by the scope, not by dragging
## each collar to a line. Right: the standing wave on the oscilloscope, which
## settles onto the reference wave as the reeds come into tune; the thin trace
## is the beat of the reed in hand alone.
func _draw_zann(w: float, _h: float) -> void:
	var sig := ApparatusKit.COL_SIGNAL
	var slot_w := _reed_slot_w()
	var top := TRACK_TOP
	var bot := _track_bottom()
	for i in range(5):
		var rx := REED_X0 + slot_w * (float(i) + 0.5)
		var sel := (i == screen.zann_selected)
		var matched := (screen.zann_reeds[i] == screen.zann_target[i])
		var track := Rect2(Vector2(rx - 13.0, top), Vector2(26.0, bot - top))
		draw_rect(track, ApparatusKit.PLATE_BG, true)
		draw_rect(track, MenuStyle.COL_BRASS_HI if sel else MenuStyle.COL_BRASS_DIM, false, 2.0 if sel else 1.0)
		# Five pitch stops engraved on the track
		for k in range(5):
			var sy := lerpf(bot - 16.0, top + 16.0, float(k) / 4.0)
			draw_line(Vector2(rx - 5.0, sy), Vector2(rx + 5.0, sy), Color(MenuStyle.COL_BRASS, 0.3), 1.0)
		# The harmonic notch: shown only once found, or to a mind that already hears it
		if screen.zann_notch_visible(i):
			var ty := lerpf(bot - 16.0, top + 16.0, float(screen.zann_target[i]) / 4.0)
			draw_line(Vector2(rx - 20.0, ty), Vector2(rx + 20.0, ty), Color(sig, 1.0 if matched else 0.55), 2.0)
		# The brass collar where the reed sits now
		var cy := lerpf(bot - 16.0, top + 16.0, float(screen.zann_reeds[i]) / 4.0)
		var collar := Rect2(Vector2(rx - 11.0, cy - 8.0), Vector2(22.0, 16.0))
		draw_rect(collar, sig if matched else MenuStyle.COL_BRASS_HI, true)
		draw_line(Vector2(rx - 6.0, cy), Vector2(rx + 6.0, cy), Color(MenuStyle.COL_INK, 0.75), 1.5)
		ApparatusKit.draw_text(self, Vector2(rx - 20.0, top - 8.0), str(i + 1), MenuStyle.FS_CAPTION, sig if matched else (MenuStyle.COL_VELLUM if sel else MenuStyle.COL_VELLUM_DIM), 40.0, HORIZONTAL_ALIGNMENT_CENTER)
		if sel:
			draw_colored_polygon(PackedVector2Array([Vector2(rx, bot + 5.0), Vector2(rx - 6.0, bot + 13.0), Vector2(rx + 6.0, bot + 13.0)]), MenuStyle.COL_BRASS_HI)

	var ox0 := w * 0.56
	var ow := w - ox0 - 28.0
	var scope := Rect2(Vector2(ox0, top), Vector2(ow, bot - top))
	var ocy := scope.position.y + scope.size.y * 0.5
	draw_rect(scope, Color(0.02, 0.022, 0.022, 1.0), true)
	for g in range(1, 4):
		var gx := ox0 + ow * float(g) / 4.0
		draw_line(Vector2(gx, scope.position.y + 4.0), Vector2(gx, scope.end.y - 4.0), Color(MenuStyle.COL_BRASS, 0.12), 1.0)
	draw_line(Vector2(ox0 + 4.0, ocy), Vector2(ox0 + ow - 4.0, ocy), Color(MenuStyle.COL_BRASS, 0.18), 1.0)
	draw_rect(scope, MenuStyle.COL_BRASS, false, 1.0)
	var err := 0.0
	for i in range(5):
		err += absf(float(screen.zann_reeds[i] - screen.zann_target[i]))
	var tuned := err < 0.05
	var amp := minf(28.0, scope.size.y * 0.2)
	var pts_t := PackedVector2Array()
	var pts_c := PackedVector2Array()
	for s in range(64):
		var u := float(s) / 63.0
		var x := ox0 + 8.0 + u * (ow - 16.0)
		var wt := sin(u * TAU * 2.5 + screen._anim_t * 3.2) * amp
		var wc := sin(u * TAU * (2.5 + err * 0.22) + screen._anim_t * 3.2 + err * 0.35) * minf(amp + err * 3.5, scope.size.y * 0.5 - 8.0)
		pts_t.append(Vector2(x, ocy + wt))
		pts_c.append(Vector2(x, ocy + wc))
	draw_polyline(pts_t, Color(sig, 0.5), 1.5, true)
	draw_polyline(pts_c, sig.lightened(0.2) if tuned else MenuStyle.COL_BRASS_HI, 2.2, true)
	# The reed in hand, alone: its beat against the reference slows and flattens as it nears its harmonic
	var sel_err := absf(float(screen.zann_reeds[screen.zann_selected] - screen.zann_target[screen.zann_selected]))
	if sel_err > 0.05:
		var pts_s := PackedVector2Array()
		for s in range(64):
			var u := float(s) / 63.0
			var beat := sin(u * TAU * sel_err * 1.5 + screen._anim_t * (1.2 + sel_err * 1.6))
			pts_s.append(Vector2(ox0 + 8.0 + u * (ow - 16.0), scope.end.y - 16.0 + beat * (3.0 + sel_err * 2.2)))
		draw_polyline(pts_s, Color(MenuStyle.COL_VELLUM, 0.55), 1.2, true)
	else:
		draw_line(Vector2(ox0 + 8.0, scope.end.y - 16.0), Vector2(ox0 + ow - 8.0, scope.end.y - 16.0), Color(sig, 0.8), 1.2)
	_caption(Vector2(ox0 + 8.0, scope.end.y - 26.0), "REED %d BEAT" % (screen.zann_selected + 1), MenuStyle.COL_VELLUM_DIM)
	_caption(Vector2(ox0, top - 9.0), "RESONANCE")
	_caption(Vector2(ox0, top - 9.0), "HARMONIZED" if tuned else "DISSONANT", sig if tuned else MenuStyle.COL_BRASS_HI, ow, HORIZONTAL_ALIGNMENT_RIGHT)


## Left: the sighted star-triangle, bowing as the mirror and prism are warped;
## its sides run from cold brass to verdigris as the sight converges.
## Right: the angle sum, a convergence gauge and the two vernier readings. The
## verniers show only where they stand, never where they belong; at Insight 85+
## the horizon mirror alone betrays its true mark.
func _draw_sextant(w: float, h: float) -> void:
	var sig := ApparatusKit.COL_SIGNAL
	var c := Vector2(w * 0.28, h * 0.52)
	var r := minf(96.0, h * 0.37)
	draw_circle(c, r + 12.0, ApparatusKit.PLATE_BG)
	draw_arc(c, r + 12.0, 0.0, TAU, 64, MenuStyle.COL_BRASS, 1.5, true)
	for k in range(36):
		var ta := float(k) * TAU / 36.0
		var major := k % 3 == 0
		draw_line(c + Vector2(cos(ta), sin(ta)) * (r + (4.0 if major else 7.0)), c + Vector2(cos(ta), sin(ta)) * (r + 11.0), Color(MenuStyle.COL_BRASS, 0.8 if major else 0.4), 1.0)
	var dm := float(screen.sextant_mirror - screen.sextant_target_m)
	var dp := float(screen.sextant_prism - screen.sextant_target_p)
	var warp := 0.34 - (absf(dm) * 0.08 + absf(dp) * 0.08)
	var rr := r * 0.9
	var verts := [
		c + Vector2(0.0, -rr * 0.92),
		c + Vector2(rr * 0.88 + dm * 6.0, rr * 0.62),
		c + Vector2(-rr * 0.88 + dp * 6.0, rr * 0.62),
	]
	var matched := (screen.sextant_mirror == screen.sextant_target_m and screen.sextant_prism == screen.sextant_target_p)
	# Hot / cold: 0 when the sight is as far out as it can be, 1 when it closes
	var heat := screen.get_sextant_convergence()
	var edge_col := sig.lightened(0.15) if matched else Color(0.46, 0.52, 0.60).lerp(MenuStyle.COL_BRASS_HI, heat)
	for i in range(3):
		var p0: Vector2 = verts[i]
		var p1: Vector2 = verts[(i + 1) % 3]
		var mid := (p0 + p1) * 0.5
		var outward := (mid - c).normalized() * (rr * warp)
		var curve_pts := PackedVector2Array()
		for k in range(17):
			var t := float(k) / 16.0
			var q0 := p0.lerp(mid + outward, t)
			var q1 := (mid + outward).lerp(p1, t)
			curve_pts.append(q0.lerp(q1, t))
		draw_polyline(curve_pts, edge_col, 2.4, true)
	for i in range(3):
		draw_circle(verts[i], 4.5, MenuStyle.COL_VELLUM)
		draw_circle(verts[i], 2.0, MenuStyle.COL_INK)

	var tx := w * 0.56
	var tw := w - tx - 28.0
	_caption(Vector2(tx, 46.0), "ANGLE SUM OF THE SIGHTED TRIANGLE", MenuStyle.COL_BRASS, tw)
	ApparatusKit.draw_text(self, Vector2(tx, 86.0), "%d°" % screen.get_sextant_angle_sum(), 34, sig.lightened(0.15) if matched else MenuStyle.COL_VELLUM, tw)
	ApparatusKit.draw_text(self, Vector2(tx + 92.0, 86.0), "of 225°", MenuStyle.FS_BODY, MenuStyle.COL_VELLUM_DIM, tw - 92.0)
	# Convergence gauge under the sum
	var conv := Rect2(Vector2(tx, 98.0), Vector2(tw, 8.0))
	draw_rect(conv, ApparatusKit.PLATE_BG, true)
	draw_rect(Rect2(conv.position + Vector2(1.0, 1.0), Vector2((tw - 2.0) * heat, 6.0)), sig if matched else Color(0.46, 0.52, 0.60).lerp(MenuStyle.COL_BRASS_HI, heat), true)
	draw_rect(conv, MenuStyle.COL_BRASS_DIM, false, 1.0)
	var rows := [
		["HORIZON MIRROR", screen.sextant_mirror, screen.sextant_target_m],
		["ELDER PRISM", screen.sextant_prism, screen.sextant_target_p],
	]
	for i in range(2):
		var y := 134.0 + float(i) * 44.0
		_caption(Vector2(tx, y - 16.0), String(rows[i][0]))
		var minus_rect := Rect2(Vector2(tx, y - 10.0), Vector2(22.0, 22.0))
		var plus_rect := Rect2(Vector2(tx + 72.0, y - 10.0), Vector2(22.0, 22.0))
		draw_rect(minus_rect, ApparatusKit.PLATE_BG, true)
		draw_rect(minus_rect, MenuStyle.COL_BRASS_DIM, false, 1.0)
		ApparatusKit.draw_text(self, Vector2(tx, y + 6.0), "◀", MenuStyle.FS_CAPTION, MenuStyle.COL_BRASS_HI, 22.0, HORIZONTAL_ALIGNMENT_CENTER)
		ApparatusKit.draw_text(self, Vector2(tx + 24.0, y + 6.0), ("%+d" % int(rows[i][1])) if int(rows[i][1]) != 0 else "0", MenuStyle.FS_HEADER, sig.lightened(0.15) if matched else MenuStyle.COL_VELLUM, 46.0, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(plus_rect, ApparatusKit.PLATE_BG, true)
		draw_rect(plus_rect, MenuStyle.COL_BRASS_DIM, false, 1.0)
		ApparatusKit.draw_text(self, Vector2(tx + 72.0, y + 6.0), "▶", MenuStyle.FS_CAPTION, MenuStyle.COL_BRASS_HI, 22.0, HORIZONTAL_ALIGNMENT_CENTER)
		var note := screen.sextant_vernier_note(i)
		if note != "":
			ApparatusKit.draw_text(self, Vector2(tx + 100.0, y + 4.0), note, MenuStyle.FS_CAPTION, sig, maxf(40.0, tw - 100.0))


## Three metal strips of wave-script. Each locks (verdigris) when its crest
## sits on the brass centre hairline.
func _draw_yith(w: float, h: float) -> void:
	var sig := ApparatusKit.COL_SIGNAL
	var cx := w * 0.5
	var x0 := 84.0
	var x1 := w - 28.0
	var all_ok := true
	var roman := ["I", "II", "III"]
	for r in range(3):
		var y0 := STRIP_TOP + float(r) * STRIP_STEP
		var sel := (r == screen.yith_selected)
		var ok := (screen.yith_offsets[r] == screen.yith_target[r])
		if not ok:
			all_ok = false
		var rect := Rect2(Vector2(x0, y0), Vector2(x1 - x0, 46.0))
		draw_rect(rect, ApparatusKit.PLATE_BG, true)
		draw_rect(rect, sig if ok else (MenuStyle.COL_BRASS_HI if sel else MenuStyle.COL_BRASS_DIM), false, 2.0 if sel else 1.0)
		var delta_off := float(screen.yith_offsets[r] - screen.yith_target[r])
		var pts := PackedVector2Array()
		for i in range(61):
			var u := float(i) / 60.0
			var px := x0 + 8.0 + u * (x1 - x0 - 16.0)
			var phase := (u - 0.5) * TAU * 3.0 + delta_off * (TAU / 5.0)
			pts.append(Vector2(px, y0 + 23.0 - cos(phase) * 12.5))
		draw_polyline(pts, sig.lightened(0.15) if ok else MenuStyle.COL_VELLUM, 2.0, true)
		# Strip number in the left gutter, with a caret on the strip in hand
		ApparatusKit.draw_text(self, Vector2(40.0, y0 + 28.0), roman[r], MenuStyle.FS_BODY, sig if ok else (MenuStyle.COL_BRASS_HI if sel else MenuStyle.COL_VELLUM_DIM), 36.0)
		if sel:
			draw_colored_polygon(PackedVector2Array([Vector2(26.0, y0 + 17.0), Vector2(34.0, y0 + 23.0), Vector2(26.0, y0 + 29.0)]), MenuStyle.COL_BRASS_HI)
	# Centre hairline over all three strips
	var hair_bot := STRIP_TOP + 2.0 * STRIP_STEP + 52.0
	draw_line(Vector2(cx, STRIP_TOP - 8.0), Vector2(cx, hair_bot), MenuStyle.COL_BRASS_HI, 1.5)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 5.0, STRIP_TOP - 12.0), Vector2(cx + 5.0, STRIP_TOP - 12.0), Vector2(cx, STRIP_TOP - 5.0)]), MenuStyle.COL_BRASS_HI)
	var msg := "\"July 17, 1935 — Great Sandy Desert — W. Dyer\"" if all_ok else "The cursive plate beneath stays covered."
	ApparatusKit.draw_text(self, Vector2(28.0, h - 22.0), msg, MenuStyle.FS_CAPTION, sig.lightened(0.15) if all_ok else MenuStyle.COL_VELLUM_DIM, w - 56.0, HORIZONTAL_ALIGNMENT_CENTER)


## Left: the bearing ring and needle. Right: the two ear-tube gauges, the
## bearing in degrees and whether the Morse key has been tapped. Each ear-tube
## reads its own side: the carrier is louder in the tube it lies toward, and
## the two only stand level (and full) when the needle is centred on it. The
## needle and readout stay plain brass until a Morse ping comes back.
func _draw_hydrophone(w: float, h: float) -> void:
	var sig := ApparatusKit.COL_SIGNAL
	var c := _hydro_center()
	var r := minf(100.0, h * 0.5 - 30.0)
	var matched := screen.hydro_ping_returned()
	draw_circle(c, r, ApparatusKit.PLATE_BG)
	draw_arc(c, r, 0.0, TAU, 64, MenuStyle.COL_BRASS, 2.0, true)
	draw_arc(c, r - 16.0, 0.0, TAU, 64, Color(MenuStyle.COL_BRASS, 0.25), 1.0, true)
	for i in range(36):
		var a := -PI * 0.5 + float(i) * (TAU / 36.0)
		var major := i % 3 == 0
		draw_line(c + Vector2(cos(a), sin(a)) * (r - (12.0 if major else 6.0)), c + Vector2(cos(a), sin(a)) * (r - 1.0), MenuStyle.COL_BRASS_HI if major else MenuStyle.COL_BRASS_DIM, 1.5 if major else 1.0)
	for q in range(4):
		var qa := -PI * 0.5 + float(q) * PI * 0.5
		var lp := c + Vector2(cos(qa), sin(qa)) * (r - 27.0)
		_caption(lp + Vector2(-20.0, 4.0), "%03d" % (q * 90), MenuStyle.COL_VELLUM_DIM, 40.0, HORIZONTAL_ALIGNMENT_CENTER)
	var cur_a := -PI * 0.5 + float(screen.hydro_bearing) * (TAU / 12.0)
	var needle := sig.lightened(0.15) if matched else MenuStyle.COL_VELLUM
	var tip := c + Vector2(cos(cur_a), sin(cur_a)) * (r - 14.0)
	draw_line(c - Vector2(cos(cur_a), sin(cur_a)) * 14.0, tip, needle, 2.5, true)
	draw_circle(tip, 3.5, needle)
	draw_circle(c, 6.0, MenuStyle.COL_BRASS_HI)
	draw_circle(c, 2.5, MenuStyle.COL_INK)

	var ears := screen.get_hydro_ear_levels()
	var bx := w * 0.56
	var bw := w - bx - 28.0
	var gauges := ["PORT EAR-TUBE", "STARBOARD EAR-TUBE"]
	for g in range(2):
		var gy := 50.0 + float(g) * 46.0
		var level: float = ears[g]
		_caption(Vector2(bx, gy - 6.0), gauges[g])
		_caption(Vector2(bx, gy - 6.0), "%d%%" % roundi(level * 100.0), sig if matched else MenuStyle.COL_VELLUM_DIM, bw, HORIZONTAL_ALIGNMENT_RIGHT)
		var bar := Rect2(Vector2(bx, gy), Vector2(bw, 14.0))
		draw_rect(bar, ApparatusKit.PLATE_BG, true)
		draw_rect(Rect2(bar.position + Vector2(2.0, 2.0), Vector2((bw - 4.0) * level, 10.0)), sig if matched else MenuStyle.COL_BRASS_HI, true)
		for k in range(1, 10):
			var kx := bx + bw * float(k) / 10.0
			draw_line(Vector2(kx, gy + 1.0), Vector2(kx, gy + 13.0), Color(MenuStyle.COL_INK, 0.8), 1.0)
		draw_rect(bar, MenuStyle.COL_BRASS_DIM, false, 1.0)
	draw_line(Vector2(bx, 124.0), Vector2(bx + bw, 124.0), MenuStyle.COL_BRASS_DIM, 1.0)
	_caption(Vector2(bx, 146.0), "BEARING")
	ApparatusKit.draw_text(self, Vector2(bx, 184.0), "%03d°" % (screen.hydro_bearing * 30), 34, sig.lightened(0.15) if matched else MenuStyle.COL_VELLUM, 110.0)
	if matched:
		ApparatusKit.draw_text(self, Vector2(bx + 110.0, 184.0), "ON CARRIER", MenuStyle.FS_CAPTION, sig, bw - 110.0)
	# Morse key lamp
	var lamp := Vector2(bx + 6.0, 214.0)
	draw_circle(lamp, 5.0, sig if screen.hydro_pinged else ApparatusKit.PLATE_BG)
	draw_arc(lamp, 5.0, 0.0, TAU, 20, MenuStyle.COL_BRASS, 1.0, true)
	_caption(Vector2(bx + 20.0, 218.0), "MORSE KEY · PING SENT" if screen.hydro_pinged else "MORSE KEY · IDLE", sig if screen.hydro_pinged else MenuStyle.COL_VELLUM_DIM, bw - 20.0)


## Top: the streak plate with the specimen and its readings. Bottom: the three
## classification drawers; the one in hand is rimmed in bright brass.
func _draw_assay(w: float, h: float) -> void:
	var sig := ApparatusKit.COL_SIGNAL
	var streak_cols := [Color(0.42, 0.78, 0.50), Color(0.66, 0.40, 0.82), Color(0.62, 0.84, 0.88)]
	var labels := ["ABYSSAL GOLD", "YUGGOTH TOK'L", "ELDER SOAPSTONE"]
	var tested: bool = screen.assay_reagent_tested

	var plate := Rect2(Vector2(28.0, 24.0), Vector2(w - 56.0, h - 96.0 - 24.0 - 16.0))
	draw_rect(plate, ApparatusKit.PLATE_BG, true)
	draw_rect(plate, MenuStyle.COL_BRASS_DIM, false, 1.0)
	var disc := Vector2(plate.position.x + 62.0, plate.position.y + plate.size.y * 0.5)
	var disc_r := minf(34.0, plate.size.y * 0.5 - 12.0)
	var scol: Color = streak_cols[screen.assay_target] if tested else Color(0.50, 0.48, 0.44)
	draw_circle(disc, disc_r + 5.0, ApparatusKit.WELL_BG)
	draw_arc(disc, disc_r + 5.0, 0.0, TAU, 40, MenuStyle.COL_BRASS, 1.5, true)
	draw_circle(disc, disc_r, scol)
	draw_circle(disc + Vector2(-disc_r * 0.3, -disc_r * 0.3), disc_r * 0.22, Color(1, 1, 1, 0.16))
	var tx := plate.position.x + 128.0
	var tw := plate.end.x - tx - 14.0
	var mid_y := plate.position.y + plate.size.y * 0.5
	_caption(Vector2(tx, mid_y - 28.0), "SPECIFIC GRAVITY")
	ApparatusKit.draw_text(self, Vector2(tx, mid_y - 8.0), "%.1f g/cm³" % screen.assay_sg, MenuStyle.FS_BODY, MenuStyle.COL_VELLUM, tw)
	_caption(Vector2(tx, mid_y + 16.0), "ACID REAGENT")
	ApparatusKit.draw_text(self, Vector2(tx, mid_y + 36.0), "Reacted — read the streak" if tested else "Untested", MenuStyle.FS_BODY, sig.lightened(0.15) if tested else MenuStyle.COL_VELLUM_DIM, tw)

	for i in range(3):
		var sel := (i == screen.assay_selected)
		var br := _assay_tile(i)
		draw_rect(br, Color(MenuStyle.COL_BRASS, 0.14) if sel else ApparatusKit.PLATE_BG, true)
		draw_rect(br, MenuStyle.COL_BRASS_HI if sel else MenuStyle.COL_BRASS_DIM, false, 2.0 if sel else 1.0)
		_caption(br.position + Vector2(12.0, 22.0), "%d · %s" % [i + 1, MythosPuzzleScreen.ASSAY_KEYS[i]], MenuStyle.COL_BRASS_HI if sel else MenuStyle.COL_BRASS, br.size.x - 24.0)
		ApparatusKit.draw_text(self, br.position + Vector2(12.0, 46.0), labels[i], MenuStyle.FS_BODY, MenuStyle.COL_VELLUM if sel else MenuStyle.COL_VELLUM_DIM, br.size.x - 24.0)
