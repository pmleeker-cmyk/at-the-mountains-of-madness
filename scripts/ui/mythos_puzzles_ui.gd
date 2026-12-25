extends Control
class_name MythosPuzzlesUI

const COL_SNOW := Color(0.91, 0.89, 0.82)
const COL_BRASS := Color(0.72, 0.58, 0.34)
const COL_BRASS_HI := Color(0.86, 0.75, 0.54)
const COL_FLARE_HI := Color(0.95, 0.41, 0.33)
const COL_CYAN := Color(0.61, 0.90, 0.93)
const COL_VIOLET := Color(0.74, 0.46, 0.96)
const COL_BLOOD_BRASS := Color(0.66, 0.22, 0.19)

var active_kind: String = "" # "zann_pipe", "gilman_sextant", "yith_scroll", "u29_hydrophone", "geology_assay"
var active_id: String = ""
var _on_solved: Callable

var _overlay: ColorRect
var _card: PanelContainer
var _card_sb: StyleBoxFlat
var _head_lbl: Label
var _sub_lbl: Label
var _canvas: _MythosSlateCanvas
var _status_lbl: Label
var _ctrl_box: HBoxContainer
var _whisper_lbl: Label

# Puzzle states (all deterministic from seed + hotspot id)
var zann_selected: int = 0
var zann_reeds: Array[int] = [0, 2, 1, 3, 2]
var zann_target: Array[int] = [2, 4, 1, 3, 0]

var sextant_mirror: int = -2 # -4..4
var sextant_prism: int = 2   # -4..4
var sextant_target_m: int = 2
var sextant_target_p: int = -1

var yith_selected: int = 0
var yith_offsets: Array[int] = [1, 3, 2]
var yith_target: Array[int] = [3, 0, 4]

var hydro_bearing: int = 2   # 0..11 (30 deg steps)
var hydro_target: int = 7
var hydro_pinged: bool = false

var assay_selected: int = 0  # 0..2
var assay_target: int = 1    # 0=Abyssal Gold, 1=Yuggoth Tok'l, 2=Elder Soapstone
var assay_reagent_tested: bool = false

var _anim_t: float = 0.0
var _shock_t: float = 0.0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _make_card_style(border_col: Color = COL_BRASS, bg_col: Color = Color(0.082, 0.076, 0.068, 0.98)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


func _make_btn_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


func _style_btn(btn: Button, accent_cyan: bool = false, danger: bool = false) -> void:
	var bc := COL_FLARE_HI if danger else (COL_CYAN if accent_cyan else COL_BRASS)
	var bg := Color(0.08, 0.14, 0.16, 0.96) if accent_cyan else Color(0.14, 0.12, 0.09, 0.95)
	btn.add_theme_stylebox_override("normal", _make_btn_style(bg, bc))
	btn.add_theme_stylebox_override("hover", _make_btn_style(bc, COL_BRASS_HI))
	btn.add_theme_stylebox_override("pressed", _make_btn_style(bc.darkened(0.2), COL_BRASS_HI))
	btn.add_theme_color_override("font_color", COL_FLARE_HI if danger else (COL_CYAN if accent_cyan else COL_SNOW))
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.04))


func _build_ui() -> void:
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_overlay.color = Color(0.02, 0.024, 0.032, 0.86)
	_overlay.visible = false
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	_overlay.add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(664, 488)
	_card_sb = _make_card_style()
	_card.add_theme_stylebox_override("panel", _card_sb)
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_head_lbl = Label.new()
	_head_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head_lbl.add_theme_font_size_override("font_size", 15)
	_head_lbl.add_theme_color_override("font_color", COL_BRASS_HI)
	top.add_child(_head_lbl)

	var esc_btn := Button.new()
	esc_btn.text = "STEP BACK [ESC]"
	_style_btn(esc_btn)
	esc_btn.pressed.connect(close_puzzle)
	top.add_child(esc_btn)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", Color(0.86, 0.83, 0.76, 0.92))
	vb.add_child(_sub_lbl)

	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.045, 0.05, 0.058, 1.0)
	fsb.border_color = Color(0.56, 0.46, 0.28, 0.92)
	fsb.set_border_width_all(2)
	fsb.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", fsb)
	vb.add_child(frame)

	_canvas = _MythosSlateCanvas.new()
	_canvas.owner_ui = self
	_canvas.custom_minimum_size = Vector2(612, 262)
	frame.add_child(_canvas)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", COL_SNOW)
	vb.add_child(_status_lbl)

	_ctrl_box = HBoxContainer.new()
	_ctrl_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_ctrl_box.add_theme_constant_override("separation", 8)
	vb.add_child(_ctrl_box)

	_whisper_lbl = Label.new()
	_whisper_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_whisper_lbl.add_theme_font_size_override("font_size", 11)
	_whisper_lbl.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_whisper_lbl.visible = false
	vb.add_child(_whisper_lbl)


func tick_psychosis(delta: float, strain: float, tier: int, tilt_rad: float) -> void:
	_anim_t += delta
	if _shock_t > 0.0:
		_shock_t = maxf(0.0, _shock_t - delta)
	if not _overlay or not _overlay.visible:
		if _card:
			_card.rotation = 0.0
		return
	_card.pivot_offset = _card.size * 0.5
	_card.rotation = lerpf(_card.rotation, tilt_rad * 0.48, clampf(delta * 5.0, 0.0, 1.0))
	if _card_sb:
		_card_sb.border_color = COL_BRASS.lerp(COL_BLOOD_BRASS, strain * 0.65)
	if _whisper_lbl:
		_whisper_lbl.visible = tier >= 1
		if tier >= 1:
			var idx := int(floor(_anim_t / 8.0)) % MythosData.POLARIS_MARGINALIA.size()
			_whisper_lbl.text = MythosData.POLARIS_MARGINALIA[idx]
			_whisper_lbl.modulate.a = 0.48 + 0.35 * strain
	if _canvas:
		_canvas.queue_redraw()


func open_puzzle(kind: String, pid: String, on_solved: Callable) -> void:
	if not GameState.started or GameState.ended:
		return
	active_kind = kind
	active_id = pid
	_on_solved = on_solved
	_shock_t = 0.0

	var rng := GameState.make_rng(GameState.seed_code + "-PUZ-" + pid)
	match kind:
		"zann_pipe":
			_head_lbl.text = "FIVE-REED HARMONIC PITCH-PIPE · COUNTER-PIPING"
			_sub_lbl.text = "Select reed [1–5 or A/D], tune pitch [W/S or Click], and sound the counter-chord [E / Enter / Space] to flatten the void dissonance."
			zann_selected = 0
			zann_target = [
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
				rng.randi_range(0, 4),
			]
			zann_reeds = [
				(zann_target[0] + 2) % 5,
				(zann_target[1] + 3) % 5,
				(zann_target[2] + 1) % 5,
				zann_target[3],
				(zann_target[4] + 4) % 5,
			]
			_status_lbl.text = "Align all 5 brass reed collars to the cyan harmonic notches, then sound the chord."
		"gilman_sextant":
			_head_lbl.text = "GILMAN'S NON-EUCLIDEAN BRASS SEXTANT · 4D FOLD"
			_sub_lbl.text = "Adjust Horizon Mirror [A/D] and Elder Prism Curvature [W/S] until the sighted star-triangle angles sum to 225° (5 × 45°), then lock [E]."
			sextant_target_m = rng.randi_range(-3, 3)
			if sextant_target_m == 0:
				sextant_target_m = 2
			sextant_target_p = rng.randi_range(-3, 3)
			if sextant_target_p == 0:
				sextant_target_p = -2
			sextant_mirror = clampi(-sextant_target_m, -4, 4)
			sextant_prism = 0
			_status_lbl.text = "Warp both vernier axes until the hyperbolic angle sum locks onto 225°."
		"yith_scroll":
			_head_lbl.text = "YITHIAN RUSTLESS SCROLL-CASE · TEMPORAL INDEX"
			_sub_lbl.text = "Select metal strip [1–3 or W/S] and shift wave-script [A/D or Click] until all 3 curvilinear crests align at the center hairline, then decode [E]."
			yith_selected = 0
			yith_target = [rng.randi_range(0, 4), rng.randi_range(0, 4), rng.randi_range(0, 4)]
			yith_offsets = [(yith_target[0] + 2) % 5, (yith_target[1] + 4) % 5, (yith_target[2] + 1) % 5]
			_status_lbl.text = "Phase-lock the three pre-Cambrian wave strips to expose the bottom cursive plate."
		"u29_hydrophone":
			_head_lbl.text = "KAISERLICHE MARINE U-29 · BRASS HYDROPHONE & MORSE KEY"
			_sub_lbl.text = "Rotate hydrophone bearing [A/D or Click] until Left/Right ear-tube needles peak, tap Morse Ping [Space / W], and lock [E]."
			hydro_target = rng.randi_range(0, 11)
			hydro_bearing = (hydro_target + 5) % 12
			hydro_pinged = false
			_status_lbl.text = "Sweep 360° bearings to locate the resonant submarine carrier reflection."
		"geology_assay":
			_head_lbl.text = "MISKATONIC DEPT. OF GEOLOGY · 1931 MINERALOGY ASSAY"
			_sub_lbl.text = "Drop acid reagent [Space / W] to observe Specific Gravity & Streak reaction, then classify specimen [1–3 or A/D] and confirm [E]."
			assay_target = rng.randi_range(0, 2)
			assay_selected = (assay_target + 1) % 3
			assay_reagent_tested = false
			_status_lbl.text = "Run reagent drop test [Space] or inspect specific-gravity balance to identify the non-terrestrial alloy."

	_status_lbl.add_theme_color_override("font_color", COL_SNOW)
	_rebuild_controls()
	GameState.mythos_puzzle_open = true
	_overlay.visible = true
	AudioEngine.play_sfx("brass")
	_canvas.queue_redraw()


func close_puzzle() -> void:
	if not GameState.mythos_puzzle_open:
		return
	GameState.mythos_puzzle_open = false
	active_kind = ""
	if _overlay:
		_overlay.visible = false


func _rebuild_controls() -> void:
	for c in _ctrl_box.get_children():
		c.queue_free()

	var b_left := Button.new()
	b_left.text = "◀ [A]"
	_style_btn(b_left)
	b_left.pressed.connect(func(): adjust_x(-1))
	_ctrl_box.add_child(b_left)

	var b_up := Button.new()
	b_up.text = "▲ [W]"
	_style_btn(b_up)
	b_up.pressed.connect(func(): adjust_y(1))
	_ctrl_box.add_child(b_up)

	var b_dn := Button.new()
	b_dn.text = "▼ [S]"
	_style_btn(b_dn)
	b_dn.pressed.connect(func(): adjust_y(-1))
	_ctrl_box.add_child(b_dn)

	var b_right := Button.new()
	b_right.text = "[D] ▶"
	_style_btn(b_right)
	b_right.pressed.connect(func(): adjust_x(1))
	_ctrl_box.add_child(b_right)

	if active_kind in ["u29_hydrophone", "geology_assay"]:
		var b_aux := Button.new()
		b_aux.text = "MORSE PING [SPACE]" if active_kind == "u29_hydrophone" else "ACID DROP [SPACE]"
		_style_btn(b_aux, true)
		b_aux.pressed.connect(trigger_aux_action)
		_ctrl_box.add_child(b_aux)

	var b_ok := Button.new()
	b_ok.text = "ENGAGE / CONFIRM [E]"
	_style_btn(b_ok, true)
	b_ok.pressed.connect(func(): submit_attempt())
	_ctrl_box.add_child(b_ok)


func select_slot(idx: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	match active_kind:
		"zann_pipe":
			zann_selected = clampi(idx, 0, 4)
		"yith_scroll":
			yith_selected = clampi(idx, 0, 2)
		"geology_assay":
			assay_selected = clampi(idx, 0, 2)
	AudioEngine.play_sfx("brass", -6.0)
	_canvas.queue_redraw()


func adjust_x(step: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	match active_kind:
		"zann_pipe":
			zann_selected = posmod(zann_selected + step, 5)
			AudioEngine.play_sfx("brass", -6.0)
		"gilman_sextant":
			sextant_mirror = clampi(sextant_mirror + step, -4, 4)
			AudioEngine.play_sfx("dial_turn", -4.0)
		"yith_scroll":
			yith_offsets[yith_selected] = posmod(yith_offsets[yith_selected] + step, 5)
			AudioEngine.play_sfx("dial_turn", -4.0)
		"u29_hydrophone":
			hydro_bearing = posmod(hydro_bearing + step, 12)
			AudioEngine.play_sfx("dial_turn", -5.0)
		"geology_assay":
			assay_selected = posmod(assay_selected + step, 3)
			AudioEngine.play_sfx("brass", -5.0)
	_canvas.queue_redraw()


func adjust_y(step: int) -> void:
	if not GameState.mythos_puzzle_open:
		return
	match active_kind:
		"zann_pipe":
			zann_reeds[zann_selected] = clampi(zann_reeds[zann_selected] + step, 0, 4)
			AudioEngine.play_zann_chord([zann_reeds[zann_selected]], zann_reeds[zann_selected] == zann_target[zann_selected])
		"gilman_sextant":
			sextant_prism = clampi(sextant_prism + step, -4, 4)
			AudioEngine.play_sfx("dial_turn", -4.0)
		"yith_scroll":
			yith_selected = posmod(yith_selected - step, 3)
			AudioEngine.play_sfx("brass", -6.0)
		"u29_hydrophone", "geology_assay":
			trigger_aux_action()
	_canvas.queue_redraw()


func trigger_aux_action() -> void:
	if not GameState.mythos_puzzle_open:
		return
	if active_kind == "u29_hydrophone":
		hydro_pinged = true
		AudioEngine.play_sfx("morse_ping")
		_status_lbl.text = "MORSE PING TRANSMITTED (%d°) — Lock bearing [E] when dual phase needles peak!" % (hydro_bearing * 30)
		_status_lbl.add_theme_color_override("font_color", COL_CYAN)
	elif active_kind == "geology_assay":
		assay_reagent_tested = true
		AudioEngine.play_sfx("ammonia_hiss", -6.0)
		var hints := [
			"REAGENT BUBBLES GREEN-GOLD (SG 21.4) — Matches Deep One Abyssal Gold [1]!",
			"REAGENT SPARKS VIOLET-BLACK (SG 14.8) — Matches Yuggoth Tok'l Alloy [2]!",
			"REAGENT INERT · FIVE-FOLD CLEAVAGE (SG 4.9) — Matches Elder Star-Soapstone [3]!",
		]
		_status_lbl.text = hints[assay_target]
		_status_lbl.add_theme_color_override("font_color", COL_CYAN)
	elif active_kind == "zann_pipe":
		submit_attempt()
	_canvas.queue_redraw()


func align_to_solution_for_assist() -> void:
	# Deterministic programmatic solver hook for accessibility & automated verification
	match active_kind:
		"zann_pipe":
			for i in range(5):
				zann_reeds[i] = zann_target[i]
		"gilman_sextant":
			sextant_mirror = sextant_target_m
			sextant_prism = sextant_target_p
		"yith_scroll":
			for i in range(3):
				yith_offsets[i] = yith_target[i]
		"u29_hydrophone":
			hydro_bearing = hydro_target
			hydro_pinged = true
		"geology_assay":
			assay_reagent_tested = true
			assay_selected = assay_target
	_canvas.queue_redraw()


func get_sextant_angle_sum() -> int:
	var dm := absi(sextant_mirror - sextant_target_m)
	var dp := absi(sextant_prism - sextant_target_p)
	return 225 - (dm * 9 + dp * 6)


func submit_attempt() -> bool:
	if not GameState.mythos_puzzle_open:
		return false

	var ok := false
	var echo_cost := 12.0
	var fail_msg := "MISALIGNED — resonant vibration echoes into the dark!"

	match active_kind:
		"zann_pipe":
			ok = true
			for i in range(5):
				if zann_reeds[i] != zann_target[i]:
					ok = false
					break
			AudioEngine.play_zann_chord(zann_reeds, ok)
			echo_cost = 14.0
			fail_msg = "DISSONANT CHORD — screeching overtones ring down the gallery (+14 Echo)!"
		"gilman_sextant":
			ok = (sextant_mirror == sextant_target_m and sextant_prism == sextant_target_p)
			echo_cost = 12.0
			fail_msg = "ANGLE SUM %d° (NEEDS 225°) — prism slips against stone (+12 Echo)!" % get_sextant_angle_sum()
		"yith_scroll":
			ok = (yith_offsets[0] == yith_target[0] and yith_offsets[1] == yith_target[1] and yith_offsets[2] == yith_target[2])
			echo_cost = 10.0
			fail_msg = "WAVE-SCRIPT OUT OF PHASE — metal cylinders clatter (+10 Echo)!"
		"u29_hydrophone":
			ok = (hydro_bearing == hydro_target)
			echo_cost = 12.0
			fail_msg = "BEARING %d° OFF-CARRIER — hydrophone feedback echoes (+12 Echo)!" % (hydro_bearing * 30)
		"geology_assay":
			ok = (assay_selected == assay_target)
			echo_cost = 8.0
			fail_msg = "ASSAY MISMATCH — wrong reagent classification (+8 Echo)! Test with [Space] first."

	if not ok:
		_shock_t = 0.45
		AudioEngine.play_sfx("damage")
		GameState.emit_echo(GameState.player_x, echo_cost, 7.5)
		_status_lbl.text = fail_msg
		_status_lbl.add_theme_color_override("font_color", COL_FLARE_HI)
		_canvas.queue_redraw()
		return false

	var solved_id := active_id
	var solved_kind := active_kind
	var solved_assay := assay_target
	var cb := _on_solved
	GameState.puzzle_locks[solved_id] = true
	close_puzzle()
	AudioEngine.play_sfx("dial_lock")
	AudioEngine.play_sfx("beacon")
	if cb.is_valid():
		cb.call(solved_kind, solved_id, solved_assay)
	return true


class _MythosSlateCanvas extends Control:
	var owner_ui: MythosPuzzlesUI = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if owner_ui == null or not GameState.mythos_puzzle_open:
			return
		if event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				owner_ui.adjust_y(1)
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				owner_ui.adjust_y(-1)
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_handle_click(mb.position)
				accept_event()

	func _handle_click(pos: Vector2) -> void:
		var w := maxf(1.0, size.x)
		var h := maxf(1.0, size.y)
		match owner_ui.active_kind:
			"zann_pipe":
				if pos.x < w * 0.56:
					var slot := clampi(int((pos.x - 24.0) / ((w * 0.52) / 5.0)), 0, 4)
					owner_ui.zann_selected = slot
					var step := clampi(4 - int(((pos.y - 42.0) / maxf(1.0, h - 84.0)) * 5.0), 0, 4)
					owner_ui.zann_reeds[slot] = step
					AudioEngine.play_zann_chord([step], step == owner_ui.zann_target[slot])
					queue_redraw()
			"gilman_sextant":
				owner_ui.adjust_x(1 if pos.x >= w * 0.5 else -1)
			"yith_scroll":
				var row := clampi(int((pos.y - 26.0) / 56.0), 0, 2)
				owner_ui.yith_selected = row
				owner_ui.adjust_x(1 if pos.x >= w * 0.5 else -1)
			"u29_hydrophone":
				var c := Vector2(w * 0.34, h * 0.52)
				var ang := atan2(pos.y - c.y, pos.x - c.x) + PI * 0.5
				var b_idx := posmod(int(roundf(ang / (TAU / 12.0))), 12)
				owner_ui.hydro_bearing = b_idx
				AudioEngine.play_sfx("dial_turn", -5.0)
				queue_redraw()
			"geology_assay":
				if pos.y > h * 0.62:
					var idx := clampi(int((pos.x / w) * 3.0), 0, 2)
					owner_ui.select_slot(idx)
				else:
					owner_ui.trigger_aux_action()

	func _draw() -> void:
		if owner_ui == null:
			return
		var w := size.x
		var h := size.y
		var bg := Color(0.052, 0.058, 0.068, 1.0)
		if owner_ui._shock_t > 0.0:
			bg = bg.lerp(Color(0.24, 0.06, 0.06, 1.0), owner_ui._shock_t / 0.45)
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
		match owner_ui.active_kind:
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
			var sel := (i == owner_ui.zann_selected)
			var matched := (owner_ui.zann_reeds[i] == owner_ui.zann_target[i])
			draw_rect(Rect2(Vector2(rx - 14.0, 36.0), Vector2(28.0, h - 72.0)), Color(0.10, 0.11, 0.13, 1.0), true)
			draw_rect(Rect2(Vector2(rx - 14.0, 36.0), Vector2(28.0, h - 72.0)), COL_CYAN if sel else COL_BRASS, false, 2.0 if sel else 1.2)
			# Target harmonic notch ring
			var ty := lerpf(h - 54.0, 54.0, float(owner_ui.zann_target[i]) / 4.0)
			draw_line(Vector2(rx - 18.0, ty), Vector2(rx + 18.0, ty), Color(0.61, 0.90, 0.93, 0.72), 2.2)
			# Current brass reed collar
			var cy := lerpf(h - 54.0, 54.0, float(owner_ui.zann_reeds[i]) / 4.0)
			var col := COL_CYAN if matched else COL_BRASS_HI
			draw_rect(Rect2(Vector2(rx - 12.0, cy - 8.0), Vector2(24.0, 16.0)), col, true)
			if font:
				draw_string(font, Vector2(rx - 10.0, 26.0), "[%d]%s" % [i + 1, "✓" if matched else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_CYAN if matched else COL_SNOW)

		# Right: Oscilloscope standing wave
		var ox0 := 348.0
		var ow := w - ox0 - 22.0
		var ocy := h * 0.52
		draw_rect(Rect2(Vector2(ox0, 36.0), Vector2(ow, h - 72.0)), Color(0.03, 0.04, 0.05, 1.0), true)
		draw_rect(Rect2(Vector2(ox0, 36.0), Vector2(ow, h - 72.0)), COL_BRASS, false, 1.3)
		var err := 0.0
		for i in range(5):
			err += absf(float(owner_ui.zann_reeds[i] - owner_ui.zann_target[i]))
		var pts_t := PackedVector2Array()
		var pts_c := PackedVector2Array()
		for s in range(48):
			var u := float(s) / 47.0
			var x := ox0 + 8.0 + u * (ow - 16.0)
			var wt := sin(u * TAU * 2.5 + owner_ui._anim_t * 3.2) * 28.0
			var wc := sin(u * TAU * (2.5 + err * 0.22) + owner_ui._anim_t * 3.2 + err * 0.35) * (28.0 + err * 3.5)
			pts_t.append(Vector2(x, ocy + wt))
			pts_c.append(Vector2(x, ocy + wc))
		draw_polyline(pts_t, Color(0.61, 0.90, 0.93, 0.45), 2.0, true)
		draw_polyline(pts_c, COL_CYAN if err < 0.05 else COL_FLARE_HI, 2.2, true)
		if font:
			draw_string(font, Vector2(ox0 + 10.0, 26.0), "RESONANCE WAVE (%s)" % ("HARMONIZED" if err < 0.05 else "DISSONANT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_CYAN if err < 0.05 else COL_BRASS_HI)

	func _draw_sextant(w: float, h: float, font: Font) -> void:
		var c := Vector2(w * 0.42, h * 0.54)
		var r := 92.0
		draw_arc(c, r, 0.0, TAU, 48, Color(0.72, 0.58, 0.34, 0.45), 1.5, true)
		var dm := float(owner_ui.sextant_mirror - owner_ui.sextant_target_m)
		var dp := float(owner_ui.sextant_prism - owner_ui.sextant_target_p)
		var warp := 0.34 - (absf(dm) * 0.08 + absf(dp) * 0.08)
		var verts := [
			c + Vector2(0.0, -r * 0.92),
			c + Vector2(r * 0.88 + dm * 6.0, r * 0.62),
			c + Vector2(-r * 0.88 + dp * 6.0, r * 0.62),
		]
		var matched := (owner_ui.sextant_mirror == owner_ui.sextant_target_m and owner_ui.sextant_prism == owner_ui.sextant_target_p)
		var edge_col := COL_CYAN if matched else COL_VIOLET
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
			draw_circle(p0, 4.5, COL_SNOW)

		if font:
			var asum := owner_ui.get_sextant_angle_sum()
			draw_string(font, Vector2(w - 224.0, 62.0), "4D TRIANGLE SUM:", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_BRASS_HI)
			draw_string(font, Vector2(w - 224.0, 96.0), "%d° / 225°" % asum, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_CYAN if matched else COL_SNOW)
			draw_string(font, Vector2(w - 224.0, 134.0), "Mirror [A/D]: %+d (Target %+d)" % [owner_ui.sextant_mirror, owner_ui.sextant_target_m], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_SNOW)
			draw_string(font, Vector2(w - 224.0, 158.0), "Prism  [W/S]: %+d (Target %+d)" % [owner_ui.sextant_prism, owner_ui.sextant_target_p], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_SNOW)

	func _draw_yith(w: float, h: float, font: Font) -> void:
		var cx := w * 0.5
		draw_line(Vector2(cx, 18.0), Vector2(cx, h - 54.0), Color(0.86, 0.75, 0.54, 0.75), 1.8)
		var all_ok := true
		for r in range(3):
			var y0 := 26.0 + float(r) * 56.0
			var sel := (r == owner_ui.yith_selected)
			var ok := (owner_ui.yith_offsets[r] == owner_ui.yith_target[r])
			if not ok:
				all_ok = false
			var rect := Rect2(Vector2(28.0, y0), Vector2(w - 56.0, 44.0))
			draw_rect(rect, Color(0.08, 0.10, 0.12, 1.0), true)
			draw_rect(rect, COL_CYAN if ok else (COL_BRASS_HI if sel else COL_BRASS), false, 2.0 if sel else 1.2)
			var delta_off := float(owner_ui.yith_offsets[r] - owner_ui.yith_target[r])
			var pts := PackedVector2Array()
			for i in range(45):
				var u := float(i) / 44.0
				var px := 38.0 + u * (w - 76.0)
				var phase := (u - 0.5) * TAU * 3.0 + delta_off * (TAU / 5.0)
				var py := y0 + 22.0 - cos(phase) * 12.5
				pts.append(Vector2(px, py))
			draw_polyline(pts, COL_CYAN if ok else COL_SNOW, 2.2, true)
			if font:
				draw_string(font, Vector2(36.0, y0 + 16.0), "STRIP %d %s" % [r + 1, "✓" if ok else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_CYAN if ok else COL_BRASS_HI)
		if font:
			var msg := "CURSIVE PLATE UNLOCKED: \"July 17, 1935 — Great Sandy Desert — W. Dyer\"" if all_ok else "Align wave crests at the brass center line to expose 1935 engraving..."
			draw_string(font, Vector2(32.0, h - 20.0), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_CYAN if all_ok else COL_BRASS_HI)

	func _draw_hydrophone(w: float, h: float, font: Font) -> void:
		var c := Vector2(w * 0.34, h * 0.52)
		var r := 94.0
		draw_circle(c, r, Color(0.035, 0.05, 0.06, 1.0))
		draw_arc(c, r, 0.0, TAU, 48, COL_BRASS, 2.0, true)
		for i in range(12):
			var a := -PI * 0.5 + float(i) * (TAU / 12.0)
			draw_line(c + Vector2(cos(a), sin(a)) * (r - 10.0), c + Vector2(cos(a), sin(a)) * r, COL_BRASS_HI, 1.6)
		var cur_a := -PI * 0.5 + float(owner_ui.hydro_bearing) * (TAU / 12.0)
		var matched := (owner_ui.hydro_bearing == owner_ui.hydro_target)
		draw_line(c, c + Vector2(cos(cur_a), sin(cur_a)) * (r - 14.0), COL_CYAN if matched else COL_FLARE_HI, 3.0)
		draw_circle(c, 5.0, COL_BRASS_HI)

		var ang_diff := mini(absi(owner_ui.hydro_bearing - owner_ui.hydro_target), 12 - absi(owner_ui.hydro_bearing - owner_ui.hydro_target))
		var sig := clampf(1.0 - float(ang_diff) / 5.0, 0.08, 1.0)
		var bx := w * 0.62
		draw_rect(Rect2(Vector2(bx, 56.0), Vector2(180.0, 18.0)), Color(0.09, 0.10, 0.12, 1.0), true)
		draw_rect(Rect2(Vector2(bx, 56.0), Vector2(180.0 * sig, 18.0)), COL_CYAN if matched else COL_BRASS_HI, true)
		draw_rect(Rect2(Vector2(bx, 96.0), Vector2(180.0, 18.0)), Color(0.09, 0.10, 0.12, 1.0), true)
		draw_rect(Rect2(Vector2(bx, 96.0), Vector2(180.0 * sig, 18.0)), COL_CYAN if matched else COL_BRASS_HI, true)
		if font:
			draw_string(font, Vector2(bx, 48.0), "PORT EAR-TUBE PHASE (%d%%)" % roundi(sig * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_SNOW)
			draw_string(font, Vector2(bx, 90.0), "STBD EAR-TUBE PHASE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_SNOW)
			draw_string(font, Vector2(bx, 146.0), "BEARING: %03d° %s" % [owner_ui.hydro_bearing * 30, "[LOCKED]" if matched else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_CYAN if matched else COL_BRASS_HI)

	func _draw_assay(w: float, h: float, font: Font) -> void:
		var sg_vals := ["21.4 g/cm³ (ULTRA-DENSE)", "14.8 g/cm³ (MAGNETIC)", "4.9 g/cm³ (PENTAGONAL)"]
		var streak_cols := [Color(0.32, 0.86, 0.62), Color(0.74, 0.36, 0.92), Color(0.56, 0.86, 0.94)]
		var labels := ["[1] ABYSSAL GOLD", "[2] YUGGOTH TOK'L", "[3] ELDER SOAPSTONE"]

		# Streak plate & acid reaction drop
		var plate := Rect2(Vector2(38.0, 34.0), Vector2(w - 76.0, 108.0))
		draw_rect(plate, Color(0.09, 0.095, 0.105, 1.0), true)
		draw_rect(plate, COL_BRASS, false, 1.5)
		var scol: Color = streak_cols[owner_ui.assay_target] if owner_ui.assay_reagent_tested else Color(0.52, 0.50, 0.46)
		draw_circle(Vector2(112.0, 88.0), 28.0, scol)
		if font:
			draw_string(font, Vector2(164.0, 68.0), "SPECIFIC GRAVITY: %s" % sg_vals[owner_ui.assay_target], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_SNOW)
			var r_txt := "ACID REAGENT: ACTIVE — Select matching classification below!" if owner_ui.assay_reagent_tested else "ACID REAGENT: UNTESTED — Press [SPACE] to drop HCl reagent."
			draw_string(font, Vector2(164.0, 98.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_CYAN if owner_ui.assay_reagent_tested else COL_BRASS_HI)

		for i in range(3):
			var bw := (w - 96.0) / 3.0
			var bx := 38.0 + float(i) * (bw + 10.0)
			var sel := (i == owner_ui.assay_selected)
			var br := Rect2(Vector2(bx, 168.0), Vector2(bw, 58.0))
			draw_rect(br, Color(0.08, 0.14, 0.16, 0.95) if sel else Color(0.07, 0.07, 0.08, 0.85), true)
			draw_rect(br, COL_CYAN if sel else COL_BRASS, false, 2.0 if sel else 1.2)
			if font:
				draw_string(font, Vector2(bx + 12.0, 202.0), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_CYAN if sel else COL_SNOW)
