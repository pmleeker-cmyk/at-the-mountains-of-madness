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
var _hint_box: HBoxContainer # footer control hints
var _glyph_btns: Array[Button] = [] # the five "which seal is it" buttons

## Share of the slate that must be rubbed clear before a seal can be named. Below
## it the relief is still under frost, so a guess would be blind key-mashing.
const GUESS_CLARITY := 0.35


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


# ── INTERACTIVE 1931 CHARCOAL MURAL RUBBING & GLYPH DECRYPTION ────────────────
func _build_mural_rubbing() -> void:
	var case := ApparatusKit.build_case(ui, "BASALT RELIEF RUBBING · SEAL I", "Rub the frost from the relief, then name the Elder Seal beneath.")
	_rub_overlay = case["overlay"]
	_rub_card = case["card"]
	_rub_style = case["style"]
	_rub_head = case["head"]
	_instr_lbl = case["sub"]
	_rub_status_lbl = case["status"]
	_rub_whisper = case["whisper"]
	_hint_box = case["hints"]
	_back_btn = case["back"]
	_back_btn.focus_mode = Control.FOCUS_ALL
	_back_btn.pressed.connect(close_mural_rubbing)
	var body: VBoxContainer = case["body"]

	var slate_frame := ApparatusKit.well()
	body.add_child(slate_frame)
	_rub_slate = MuralRubbingSlate.new()
	_rub_slate.custom_minimum_size = Vector2(592, 224)
	_rub_slate.clarity_changed.connect(_on_rub_clarity_changed)
	slate_frame.add_child(_rub_slate)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", MenuStyle.GAP)
	body.add_child(prog_row)
	prog_row.add_child(ApparatusKit.engraved("CHARCOAL CLARITY"))
	_rub_clarity_bar = ProgressBar.new()
	_rub_clarity_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rub_clarity_bar.max_value = 100.0
	ApparatusKit.style_meter(_rub_clarity_bar)
	prog_row.add_child(_rub_clarity_bar)

	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 8)
	body.add_child(g_row)
	for i in range(GameState.SEAL_GLYPHS.size()):
		var g_name: String = String(GameState.SEAL_GLYPHS[i])
		var gb := ApparatusKit.action_button()
		gb.focus_mode = Control.FOCUS_ALL
		gb.text = "[%d] %s" % [i + 1, g_name]
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.pressed.connect(guess_mural_glyph.bind(g_name))
		g_row.add_child(gb)
		_glyph_btns.append(gb)

	_sweep_btn = ApparatusKit.action_button("primary")
	_sweep_btn.focus_mode = Control.FOCUS_ALL
	_sweep_btn.pressed.connect(sweep_mural_charcoal)
	(case["actions"] as HBoxContainer).add_child(_sweep_btn)
	# Up from the sweep button goes to the seals; down from the seals comes back.
	for gb in _glyph_btns:
		gb.focus_neighbor_bottom = gb.get_path_to(_sweep_btn)
	_sweep_btn.focus_neighbor_top = _sweep_btn.get_path_to(_glyph_btns[2])
	_sweep_btn.focus_neighbor_left = _sweep_btn.get_path_to(_glyph_btns[2])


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
	_rub_status_lbl.text = "Frost still hides the carving."
	_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	_sync_glyph_buttons(0.0)
	GameState.mural_rubbing_open = true
	ApparatusKit.apply_responsive_scale(_rub_card)
	_rub_overlay.visible = true
	AudioEngine.play_sfx("paper")


func refresh_hints() -> void:
	if _back_btn:
		_back_btn.text = ui.focus.hint("STEP BACK [ESC]", "STEP BACK [B]")
	if _sweep_btn:
		_sweep_btn.text = ui.focus.hint("SWEEP CHARCOAL [%s]" % GameState.key_label("dash"), "SWEEP CHARCOAL [A]")
	var pad: bool = ui.focus.using_controller
	for i in range(_glyph_btns.size()):
		var g_name: String = String(GameState.SEAL_GLYPHS[i])
		_glyph_btns[i].text = g_name if pad else "[%d] %s" % [i + 1, g_name]
	if _hint_box:
		if pad:
			ApparatusKit.set_hints(_hint_box, [["A", "Sweep / choose"], ["▲  ▼", "Reach the seals"]])
		else:
			ApparatusKit.set_hints(_hint_box, [["DRAG", "Rub by hand"], ["1–5", "Name the seal"]])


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


## True once enough frost is off the relief for a seal to be told from its neighbours.
func can_guess_glyph() -> bool:
	return get_mural_clarity() >= GUESS_CLARITY


## The seal buttons stay dim (but pressable, so the prompt can explain why) until then.
func _sync_glyph_buttons(clarity: float) -> void:
	for gb in _glyph_btns:
		gb.modulate.a = 1.0 if clarity >= GUESS_CLARITY else 0.45


func _on_rub_clarity_changed(clarity: float) -> void:
	if _rub_clarity_bar:
		_rub_clarity_bar.value = clampf(clarity * 100.0, 0.0, 100.0)
	_sync_glyph_buttons(clarity)
	if clarity >= GUESS_CLARITY and clarity < 0.55 and _rub_status_lbl:
		_rub_status_lbl.text = "Grooves showing through the rime (%d%%) — name the seal, or rub on to be sure." % roundi(clarity * 100.0)
		_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	if clarity >= 0.55 and _rub_status_lbl:
		_rub_status_lbl.text = "Relief emerging (%d%%) — name the matching seal." % roundi(clarity * 100.0)
		_rub_status_lbl.add_theme_color_override("font_color", ApparatusKit.COL_SIGNAL)


func guess_mural_glyph(glyph: String) -> bool:
	if not GameState.mural_rubbing_open or _rub_hotspot.is_empty():
		return false
	# No naming a seal that cannot be seen: no Echo, no penalty, only the charcoal's answer
	if not can_guess_glyph():
		AudioEngine.play_sfx("paper", -3.0, 0.8)
		_rub_status_lbl.text = "The slate is still white with rime (%d%%). Sweep the charcoal across the relief before naming a seal." % roundi(get_mural_clarity() * 100.0)
		_rub_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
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
	_rub_status_lbl.text = "MISMATCH · %s does not fit the grooves (+10 Echo)" % glyph
	_rub_status_lbl.add_theme_color_override("font_color", ApparatusKit.COL_STRAIN)
	return false
