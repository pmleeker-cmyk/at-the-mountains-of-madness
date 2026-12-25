class_name MuralRubbingScreen
extends RefCounted
## The charcoal mural rubbing puzzle.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _rub_overlay: ColorRect
var _rub_card: PanelContainer
var _rub_style: StyleBoxFlat
var _rub_head: Label
var _rub_clarity_bar: ProgressBar
var _rub_status_lbl: Label
var _rub_whisper: Label
var _rub_slate: MuralRubbingSlate
var _rub_hotspot: Dictionary = {}
var _rub_on_decoded: Callable


var _back_btn: Button
var _sweep_btn: Button
var _instr_lbl: Label


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


# ── INTERACTIVE 1931 CHARCOAL MURAL RUBBING & GLYPH DECRYPTION ────────────────
func _build_mural_rubbing() -> void:
	_rub_overlay = ColorRect.new()
	_rub_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rub_overlay.color = Color(0.02, 0.024, 0.032, 0.84)
	_rub_overlay.visible = false
	ui.add_child(_rub_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rub_overlay.add_child(center)

	_rub_card = PanelContainer.new()
	_rub_card.custom_minimum_size = Vector2(640, 468)
	_rub_style = MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.09, 0.082, 0.070, 0.98))
	_rub_card.add_theme_stylebox_override("panel", _rub_style)
	center.add_child(_rub_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_rub_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_rub_head = Label.new()
	_rub_head.text = "BASALT RELIEF RUBBING · SEAL I"
	_rub_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rub_head.add_theme_font_size_override("font_size", 15)
	_rub_head.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	top.add_child(_rub_head)

	var back_btn := Button.new()
	_back_btn = back_btn
	MenuStyle.style_button(back_btn)
	back_btn.pressed.connect(close_mural_rubbing)
	top.add_child(back_btn)

	var instr := Label.new()
	_instr_lbl = instr
	instr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instr.add_theme_font_size_override("font_size", 12)
	instr.add_theme_color_override("font_color", Color(0.84, 0.82, 0.76, 0.90))
	vb.add_child(instr)

	var slate_frame := PanelContainer.new()
	var sf_style := StyleBoxFlat.new()
	sf_style.bg_color = Color(0.05, 0.055, 0.062, 1.0)
	sf_style.border_color = Color(0.55, 0.45, 0.28, 0.90)
	sf_style.set_border_width_all(2)
	sf_style.set_content_margin_all(4)
	slate_frame.add_theme_stylebox_override("panel", sf_style)
	vb.add_child(slate_frame)

	_rub_slate = MuralRubbingSlate.new()
	_rub_slate.custom_minimum_size = Vector2(592, 224)
	_rub_slate.clarity_changed.connect(_on_rub_clarity_changed)
	slate_frame.add_child(_rub_slate)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	vb.add_child(prog_row)

	var c_lbl := Label.new()
	c_lbl.text = "CHARCOAL CLARITY"
	c_lbl.add_theme_font_size_override("font_size", 11)
	c_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	prog_row.add_child(c_lbl)

	_rub_clarity_bar = ProgressBar.new()
	_rub_clarity_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rub_clarity_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rub_clarity_bar.max_value = 100.0
	_rub_clarity_bar.show_percentage = false
	_rub_clarity_bar.custom_minimum_size = Vector2(0, 10)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.055, 0.06, 0.95)
	bar_bg.border_color = Color(0.35, 0.29, 0.19, 0.8)
	bar_bg.set_border_width_all(1)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = MenuStyle.COL_CYAN
	_rub_clarity_bar.add_theme_stylebox_override("background", bar_bg)
	_rub_clarity_bar.add_theme_stylebox_override("fill", bar_fill)
	prog_row.add_child(_rub_clarity_bar)

	var sweep_btn := Button.new()
	_sweep_btn = sweep_btn
	MenuStyle.style_button(sweep_btn, false, true)
	sweep_btn.pressed.connect(sweep_mural_charcoal)
	prog_row.add_child(sweep_btn)

	_rub_status_lbl = Label.new()
	_rub_status_lbl.text = "Rub frost off the stone relief to reveal the incised Elder glyph."
	_rub_status_lbl.add_theme_font_size_override("font_size", 12)
	_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	vb.add_child(_rub_status_lbl)

	var g_row := HBoxContainer.new()
	g_row.alignment = BoxContainer.ALIGNMENT_CENTER
	g_row.add_theme_constant_override("separation", 8)
	vb.add_child(g_row)
	for i in range(GameState.SEAL_GLYPHS.size()):
		var g_name: String = String(GameState.SEAL_GLYPHS[i])
		var gb := Button.new()
		gb.text = "[%d] %s" % [i + 1, g_name]
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MenuStyle.style_button(gb)
		gb.pressed.connect(guess_mural_glyph.bind(g_name))
		g_row.add_child(gb)

	_rub_whisper = Label.new()
	_rub_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rub_whisper.add_theme_font_size_override("font_size", 11)
	_rub_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_rub_whisper.visible = false
	vb.add_child(_rub_whisper)


func open_mural_rubbing(h: Dictionary, on_decoded: Callable) -> void:
	if not GameState.started or GameState.ended:
		return
	ui.journal.toggle_journal(false)
	ui.radio.toggle_radio(false)
	ui.star_lock.close_star_lock()
	ui.puzzle.close_puzzle()
	ui.dialog.close_log()
	_rub_hotspot = h
	_rub_on_decoded = on_decoded
	var m_idx: int = int(h.get("mural_idx", 0))
	var romans := ["I", "II", "III"]
	var rom: String = romans[m_idx] if m_idx < 3 else "I"
	_rub_head.text = "%s · CHARCOAL RUBBING (SEAL %s)" % [String(h.get("label", "ELDER MURAL")).to_upper(), rom]
	_rub_slate.setup(String(h.get("glyph", "STAR")), GameState.hash_seed(GameState.seed_code + String(h.get("id", ""))))
	_rub_clarity_bar.value = 0.0
	_rub_status_lbl.text = ui.focus.hint("Drag mouse across the frosted basalt (or press [SPACE] to sweep), then pick [1–5].", "Press [A] to sweep charcoal across the frosted basalt, then move down and pick the Seal.")
	_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	GameState.mural_rubbing_open = true
	_rub_overlay.visible = true
	AudioEngine.play_sfx("paper")


func refresh_hints() -> void:
	if _back_btn:
		_back_btn.text = ui.focus.hint("STEP BACK [ESC]", "STEP BACK [B]")
	if _sweep_btn:
		_sweep_btn.text = ui.focus.hint("SWEEP CHARCOAL [SPACE]", "SWEEP CHARCOAL [A]")
	if _instr_lbl:
		_instr_lbl.text = ui.focus.hint(
			"Drag charcoal across the frosted relief (or press [SPACE] to sweep), then identify the carved Elder Seal.",
			"Sweep charcoal across the frosted relief with [A], then move down to the Seals and identify the carved one.")


func focus_root() -> Control:
	return _rub_overlay


func default_focus() -> Control:
	return _sweep_btn


func close_mural_rubbing() -> void:
	if not GameState.mural_rubbing_open:
		return
	GameState.mural_rubbing_open = false
	if _rub_overlay:
		_rub_overlay.visible = false
	_rub_hotspot = {}


func sweep_mural_charcoal() -> void:
	if not GameState.mural_rubbing_open or not _rub_slate:
		return
	_rub_slate.sweep_stroke()
	AudioEngine.play_sfx("paper", -6.0)


func get_mural_clarity() -> float:
	return _rub_slate.get_clarity() if _rub_slate else 0.0


func _on_rub_clarity_changed(clarity: float) -> void:
	if _rub_clarity_bar:
		_rub_clarity_bar.value = clampf(clarity * 100.0, 0.0, 100.0)
	if clarity >= 0.55 and _rub_status_lbl:
		_rub_status_lbl.text = "Carved relief emerging clearly (%d%%) — select the matching Seal glyph%s." % [roundi(clarity * 100.0), ui.focus.hint(" [1–5]", " below")]
		_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_CYAN)


func guess_mural_glyph(glyph: String) -> bool:
	if not GameState.mural_rubbing_open or _rub_hotspot.is_empty():
		return false
	var target_glyph: String = String(_rub_hotspot.get("glyph", ""))
	if glyph == target_glyph:
		var cb := _rub_on_decoded
		close_mural_rubbing()
		AudioEngine.play_sfx("beacon")
		if cb.is_valid():
			cb.call()
		return true
	# Wrong identification scrapes stone and emits Echo without closing the slate
	AudioEngine.play_sfx("damage")
	GameState.emit_echo(float(_rub_hotspot.get("x", GameState.player_x)), 10.0, 6.0)
	_rub_status_lbl.text = "MISMATCH: '%s' does not fit the grooves — your pick rings against basalt (+10 Echo)." % glyph
	_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
	return false
