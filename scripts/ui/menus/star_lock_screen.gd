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
var _star_status_lbl: Label
var _star_whisper: Label
var _star_dial: StarLockDial
var _star_on_unlocked: Callable
var _star_on_forced: Callable


var _hint_btns: Dictionary = {} # footer buttons whose wording follows the device: back, lock, force
var _hint_box: HBoxContainer # footer control hints


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


# ── TACTILE 3-RING CONCENTRIC BASALT-AND-BRASS FIVE-POINTED STAR LOCK ─────────
func _build_star_lock() -> void:
	var case := ApparatusKit.build_case(ui, "FIVE-POINTED GATE · STAR-LOCK", "Turn the three rings until Seals I · II · III sit under the brass keystone.")
	_star_overlay = case["overlay"]
	_star_card = case["card"]
	_star_style = case["style"]
	_star_head = case["head"]
	_star_status_lbl = case["status"]
	_star_whisper = case["whisper"]
	_hint_box = case["hints"]

	var back_btn: Button = case["back"]
	_hint_btns["back"] = back_btn
	back_btn.pressed.connect(close_star_lock)

	var dial_frame := ApparatusKit.well()
	(case["body"] as VBoxContainer).add_child(dial_frame)
	_star_dial = StarLockDial.new()
	_star_dial.custom_minimum_size = Vector2(604, 300)
	_star_dial.dial_changed.connect(_on_star_dial_changed)
	dial_frame.add_child(_star_dial)

	var actions: HBoxContainer = case["actions"]
	var force_btn := ApparatusKit.action_button("danger")
	_hint_btns["force"] = force_btn
	force_btn.pressed.connect(force_star_lock)
	actions.add_child(force_btn)

	var lock_btn := ApparatusKit.action_button("primary")
	_hint_btns["lock"] = lock_btn
	lock_btn.pressed.connect(func(): engage_star_lock())
	actions.add_child(lock_btn)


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
	var known := 0
	for g in GameState.known_glyphs:
		if String(g) != "":
			known += 1
	_star_status_lbl.text = "%d of 3 seals decoded." % known if known < 3 else "All three seals decoded."
	_star_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM if known < 3 else ApparatusKit.COL_SIGNAL)
	GameState.star_lock_open = true
	ApparatusKit.apply_responsive_scale(_star_card)
	_star_overlay.visible = true
	AudioEngine.play_sfx("stone")


func refresh_hints() -> void:
	if _hint_btns.is_empty():
		return
	var lr := "%s · %s" % [GameState.key_label("move_left"), GameState.key_label("move_right")]
	var ud := "%s · %s" % [GameState.key_label("jump"), GameState.key_label("sneak")]
	var use_k := GameState.key_label("interact")
	_hint_btns["back"].text = ui.focus.hint("STEP BACK [ESC]", "STEP BACK [B]")
	_hint_btns["lock"].text = ui.focus.hint("ENGAGE SEAL [%s]" % use_k, "ENGAGE SEAL [A]")
	_hint_btns["force"].text = ui.focus.hint("FORCE [F] · +25 ECHO", "FORCE [Y] · +25 ECHO")
	ApparatusKit.set_hints(_hint_box, [
		[ui.focus.hint(lr, "◀  ▶"), "Spin ring", func(): rotate_star_lock_ring(-1), func(): rotate_star_lock_ring(1)],
		[ui.focus.hint(ud, "▲  ▼"), "Change ring", func(): cycle_star_lock_ring(-1), func(): cycle_star_lock_ring(1)],
	])


func focus_root() -> Control:
	return _star_overlay


func close_star_lock() -> void:
	if not GameState.star_lock_open:
		return
	GameState.star_lock_open = false
	if _star_overlay:
		_star_overlay.visible = false


## The dial draws its own ring and clue legends; this only asks it to redraw.
func _refresh_star_lock_labels() -> void:
	if _star_dial:
		_star_dial.queue_redraw()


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
	GameState.pulse_haptics(0.08, 0.04, 0.03)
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
		GameState.pulse_haptics(0.35, 0.55, 0.18)
		if cb.is_valid():
			cb.call()
		return true

	# Wrong alignment grinds basalt wheels and emits +16 Echo into the hall without closing the dial
	_star_dial.trigger_mismatch_shock()
	AudioEngine.play_sfx("damage")
	AudioEngine.play_sfx("stone")
	GameState.pulse_haptics(0.45, 0.65, 0.16)
	GameState.emit_echo(GameState.gate_x, 16.0, 9.0)
	_star_status_lbl.text = "MISALIGNED · %s · %s · %s — the star-wheels grind (+16 Echo)" % [aligned[0], aligned[1], aligned[2]]
	_star_status_lbl.add_theme_color_override("font_color", ApparatusKit.COL_STRAIN)
	return false


func force_star_lock() -> void:
	if not GameState.star_lock_open:
		return
	var cb := _star_on_forced
	close_star_lock()
	AudioEngine.play_sfx("stone")
	if cb.is_valid():
		cb.call()
