class_name StarLockScreen
extends RefCounted
## The three-ring star lock on the Five-Pointed Gate.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _star_overlay: ColorRect
var _star_card: PanelContainer
var _star_style: StyleBoxFlat
var _star_head: Label
var _star_clues_lbl: Label
var _star_status_lbl: Label
var _star_whisper: Label
var _star_ring_btn: Button
var _star_dial: StarLockDial
var _star_on_unlocked: Callable
var _star_on_forced: Callable


var _hint_btns: Dictionary = {}


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


# ── TACTILE 3-RING CONCENTRIC BASALT-AND-BRASS FIVE-POINTED STAR LOCK ─────────
func _build_star_lock() -> void:
	_star_overlay = ColorRect.new()
	_star_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_star_overlay.color = Color(0.02, 0.024, 0.032, 0.86)
	_star_overlay.visible = false
	ui.add_child(_star_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_star_overlay.add_child(center)

	_star_card = PanelContainer.new()
	_star_card.custom_minimum_size = Vector2(656, 496)
	_star_style = MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.085, 0.078, 0.068, 0.98))
	_star_card.add_theme_stylebox_override("panel", _star_style)
	center.add_child(_star_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_star_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_star_head = Label.new()
	_star_head.text = "FIVE-POINTED GATE · CONCENTRIC STAR-LOCK"
	_star_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_star_head.add_theme_font_size_override("font_size", 15)
	_star_head.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	top.add_child(_star_head)

	var back_btn := Button.new()
	_hint_btns["back"] = back_btn
	MenuStyle.style_button(back_btn)
	back_btn.pressed.connect(close_star_lock)
	top.add_child(back_btn)

	_star_clues_lbl = Label.new()
	_star_clues_lbl.text = "DECODED SEALS —  OUTER (I): ???   ·   MIDDLE (II): ???   ·   INNER (III): ???"
	_star_clues_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_clues_lbl.add_theme_font_size_override("font_size", 12)
	_star_clues_lbl.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	vb.add_child(_star_clues_lbl)

	var dial_frame := PanelContainer.new()
	var df_style := StyleBoxFlat.new()
	df_style.bg_color = Color(0.045, 0.05, 0.058, 1.0)
	df_style.border_color = Color(0.56, 0.46, 0.28, 0.92)
	df_style.set_border_width_all(2)
	df_style.set_content_margin_all(4)
	dial_frame.add_theme_stylebox_override("panel", df_style)
	vb.add_child(dial_frame)

	_star_dial = StarLockDial.new()
	_star_dial.custom_minimum_size = Vector2(604, 286)
	_star_dial.dial_changed.connect(_on_star_dial_changed)
	dial_frame.add_child(_star_dial)

	_star_status_lbl = Label.new()
	_star_status_lbl.text = "Rotate Outer, Middle, and Inner rings to align Seals I · II · III under the top brass keystone."
	_star_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_status_lbl.add_theme_font_size_override("font_size", 12)
	_star_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	vb.add_child(_star_status_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_row.add_theme_constant_override("separation", 8)
	vb.add_child(ctrl_row)

	var ccw_btn := Button.new()
	_hint_btns["ccw"] = ccw_btn
	MenuStyle.style_button(ccw_btn)
	ccw_btn.pressed.connect(func(): rotate_star_lock_ring(-1))
	ctrl_row.add_child(ccw_btn)

	_star_ring_btn = Button.new()
	_star_ring_btn.text = "RING I: OUTER [W/S · 1-3]"
	MenuStyle.style_button(_star_ring_btn, false, true)
	_star_ring_btn.pressed.connect(func(): cycle_star_lock_ring(1))
	ctrl_row.add_child(_star_ring_btn)

	var cw_btn := Button.new()
	_hint_btns["cw"] = cw_btn
	MenuStyle.style_button(cw_btn)
	cw_btn.pressed.connect(func(): rotate_star_lock_ring(1))
	ctrl_row.add_child(cw_btn)

	var lock_btn := Button.new()
	_hint_btns["lock"] = lock_btn
	MenuStyle.style_button(lock_btn, false, true)
	lock_btn.pressed.connect(func(): engage_star_lock())
	ctrl_row.add_child(lock_btn)

	var force_btn := Button.new()
	_hint_btns["force"] = force_btn
	MenuStyle.style_button(force_btn, true)
	force_btn.pressed.connect(force_star_lock)
	ctrl_row.add_child(force_btn)
	for b in [back_btn, ccw_btn, _star_ring_btn, cw_btn, lock_btn, force_btn]:
		b.focus_mode = Control.FOCUS_NONE

	_star_whisper = Label.new()
	_star_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_whisper.add_theme_font_size_override("font_size", 11)
	_star_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_star_whisper.visible = false
	vb.add_child(_star_whisper)


func open_star_lock(on_unlocked: Callable, on_forced: Callable) -> void:
	if not GameState.started or GameState.ended:
		return
	ui.journal.toggle_journal(false)
	ui.radio.toggle_radio(false)
	ui.rubbing.close_mural_rubbing()
	ui.puzzle.close_puzzle()
	ui.dialog.close_log()
	_star_on_unlocked = on_unlocked
	_star_on_forced = on_forced
	_star_dial.setup_from_gate()
	_refresh_star_lock_labels()
	_star_status_lbl.text = ui.focus.hint("Spin ring [A/D or Left/Right · Click/Drag], switch ring [W/S or 1–3], press [E/Enter] to lock.", "Spin ring [D-Pad or Stick Left/Right], switch ring [Up/Down], press [A] to lock.")
	_star_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	GameState.star_lock_open = true
	_star_overlay.visible = true
	AudioEngine.play_sfx("stone")


func refresh_hints() -> void:
	if _hint_btns.is_empty():
		return
	_hint_btns["back"].text = ui.focus.hint("STEP BACK [ESC]", "STEP BACK [B]")
	_hint_btns["ccw"].text = ui.focus.hint("◀ SPIN [A]", "◀ SPIN [LEFT]")
	_hint_btns["cw"].text = ui.focus.hint("SPIN [D] ▶", "SPIN [RIGHT] ▶")
	_hint_btns["lock"].text = ui.focus.hint("ENGAGE SEAL [E / ENTER]", "ENGAGE SEAL [A]")
	_hint_btns["force"].text = ui.focus.hint("FORCE (+25 ECHO)", "FORCE [Y] (+25 ECHO)")
	_refresh_star_lock_labels()


func focus_root() -> Control:
	return _star_overlay


func close_star_lock() -> void:
	if not GameState.star_lock_open:
		return
	GameState.star_lock_open = false
	if _star_overlay:
		_star_overlay.visible = false


func _refresh_star_lock_labels() -> void:
	if not _star_clues_lbl or not _star_dial:
		return
	var rom := ["OUTER (I)", "MIDDLE (II)", "INNER (III)"]
	var parts := []
	for i in range(3):
		var g: String = String(GameState.known_glyphs[i]) if i < GameState.known_glyphs.size() else ""
		parts.append("%s: %s" % [rom[i], g if g != "" else "???"])
	_star_clues_lbl.text = "DECODED SEALS  —   " + "   ·   ".join(parts)
	if _star_ring_btn:
		var rnames := ["RING I: OUTER", "RING II: MIDDLE", "RING III: INNER"]
		_star_ring_btn.text = "%s %s" % [rnames[clampi(_star_dial.selected_ring, 0, 2)], ui.focus.hint("[W/S · 1-3]", "[UP/DOWN]")]


func _on_star_dial_changed() -> void:
	_refresh_star_lock_labels()


func select_star_lock_ring(ring_idx: int) -> void:
	if not GameState.star_lock_open or not _star_dial:
		return
	_star_dial.select_ring(ring_idx)
	AudioEngine.play_sfx("brass", -6.0)
	_refresh_star_lock_labels()


func cycle_star_lock_ring(delta_ring: int) -> void:
	if not GameState.star_lock_open or not _star_dial:
		return
	var next_r := posmod(_star_dial.selected_ring + delta_ring, 3)
	select_star_lock_ring(next_r)


func rotate_star_lock_ring(delta_step: int) -> void:
	if not GameState.star_lock_open or not _star_dial:
		return
	_star_dial.spin_selected(delta_step)
	AudioEngine.play_sfx("dial_turn")
	_refresh_star_lock_labels()


func set_star_lock_ring_glyph(ring_idx: int, glyph: String) -> void:
	if not _star_dial:
		return
	_star_dial.set_ring_glyph(ring_idx, glyph)
	_refresh_star_lock_labels()


func get_star_lock_glyphs() -> Array:
	return _star_dial.get_aligned_glyphs() if _star_dial else []


func engage_star_lock() -> bool:
	if not GameState.star_lock_open or not _star_dial:
		return false
	var aligned := _star_dial.get_aligned_glyphs()
	GameState.gate_input = aligned.duplicate()
	var ok := aligned.size() == 3
	if ok:
		for i in range(3):
			if String(aligned[i]) != String(GameState.gate_code[i]):
				ok = false
				break
	if ok:
		GameState.gate_unlocked = true
		var cb := _star_on_unlocked
		close_star_lock()
		AudioEngine.play_sfx("dial_lock")
		AudioEngine.play_sfx("beacon")
		if cb.is_valid():
			cb.call()
		return true

	# Wrong alignment grinds basalt wheels and emits +16 Echo into the hall without closing the dial
	_star_dial.trigger_mismatch_shock()
	AudioEngine.play_sfx("damage")
	AudioEngine.play_sfx("stone")
	GameState.emit_echo(GameState.gate_x, 16.0, 9.0)
	_star_status_lbl.text = "MISALIGNED [%s · %s · %s] — basalt star-wheels grind into the dark (+16 Echo)!" % [aligned[0], aligned[1], aligned[2]]
	_star_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
	return false


func force_star_lock() -> void:
	if not GameState.star_lock_open:
		return
	var cb := _star_on_forced
	close_star_lock()
	AudioEngine.play_sfx("stone")
	if cb.is_valid():
		cb.call()
