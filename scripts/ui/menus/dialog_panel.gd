class_name DialogPanel
extends RefCounted
## The log panel: text found in the world, with optional numbered choices.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _log_panel: PanelContainer
var _log_style: StyleBoxFlat
var _log_title: Label
var _log_tag: Label
var _log_body: Label
var _log_choices_box: HFlowContainer
var _log_hint: Label
var _log_whisper: Label
var _log_choices: Array = []
var _base_log_title: String = ""


var _choice_btns: Array[Button] = []
var _raw_tag: String = "" # as passed in, before key hints are reworded
var _raw_body: String = ""


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_log_panel() -> void:
	_log_panel = PanelContainer.new()
	_log_panel.anchor_left = 0.16
	_log_panel.anchor_right = 0.84
	_log_panel.anchor_top = 1.0
	_log_panel.anchor_bottom = 1.0
	_log_panel.offset_top = -260
	_log_panel.offset_bottom = -22
	_log_style = MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.11, 0.095, 0.075, 0.97))
	_log_panel.add_theme_stylebox_override("panel", _log_style)
	_log_panel.visible = false
	ui.add_child(_log_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_log_panel.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	_log_title = Label.new()
	_log_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_title.add_theme_font_size_override("font_size", 15)
	_log_title.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	head.add_child(_log_title)

	_log_tag = Label.new()
	_log_tag.add_theme_font_size_override("font_size", 11)
	_log_tag.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
	head.add_child(_log_tag)

	_log_body = Label.new()
	_log_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_body.add_theme_font_size_override("font_size", 13)
	_log_body.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	vb.add_child(_log_body)

	_log_choices_box = HFlowContainer.new()
	_log_choices_box.add_theme_constant_override("h_separation", 8)
	_log_choices_box.add_theme_constant_override("v_separation", 8)
	vb.add_child(_log_choices_box)

	var foot := HBoxContainer.new()
	vb.add_child(foot)
	_log_whisper = Label.new()
	_log_whisper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_whisper.add_theme_font_size_override("font_size", 11)
	_log_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_log_whisper.visible = false
	foot.add_child(_log_whisper)

	_log_hint = Label.new()
	_log_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_log_hint.add_theme_font_size_override("font_size", 11)
	_log_hint.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66, 0.75))
	foot.add_child(_log_hint)


func open_log(title: String, body: String, tag: String, choices: Array) -> void:
	if not GameState.dialogue_open:
		AudioEngine.play_sfx("paper")
	GameState.dialogue_open = true
	_base_log_title = title
	_log_title.text = title
	_raw_tag = tag
	_raw_body = body
	_log_tag.text = GameState.key_text(tag)
	_log_body.text = GameState.key_text(body)
	_log_choices = choices

	for c in _log_choices_box.get_children():
		c.queue_free()
	_choice_btns.clear()

	if choices.size() > 0:
		_log_hint.visible = false
		for idx in range(choices.size()):
			var ch: Dictionary = choices[idx]
			var b := Button.new()
			b.text = _choice_text(idx)
			MenuStyle.style_button(b, bool(ch.get("danger", false)))
			var captured_idx := idx
			b.pressed.connect(func(): select_log_choice(captured_idx))
			_log_choices_box.add_child(b)
			_choice_btns.append(b)
	else:
		_log_hint.visible = true

	_log_panel.visible = true


func _choice_text(idx: int) -> String:
	var lbl_txt := String(_log_choices[idx]["label"])
	if ui.psychosis.get_psychosis_tier() >= 3 and lbl_txt == "Step Back":
		lbl_txt = "Step Back (don't look)"
	return "[%d] %s" % [idx + 1, GameState.key_text(lbl_txt)]


## Rewords the hints, including those of a dialog that is open right now.
func refresh_hints() -> void:
	if _log_hint:
		_log_hint.text = close_hint()
	if GameState.dialogue_open and _log_tag:
		_log_tag.text = GameState.key_text(_raw_tag)
		_log_body.text = GameState.key_text(_raw_body)
		for idx in range(mini(_choice_btns.size(), _log_choices.size())):
			if is_instance_valid(_choice_btns[idx]):
				_choice_btns[idx].text = _choice_text(idx)


func close_hint() -> String:
	return ui.focus.hint("Press E / Enter / Esc to close", "Press A or B to close")


func focus_root() -> Control:
	return _log_panel


## With a controller the highlight starts on the first choice that is not marked
## dangerous, so pressing A twice by habit never picks the drastic option.
func default_focus() -> Control:
	var fallback: Control = null
	for idx in range(_choice_btns.size()):
		var b := _choice_btns[idx]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		if fallback == null:
			fallback = b
		if idx < _log_choices.size() and not bool(_log_choices[idx].get("danger", false)):
			return b
	return fallback


func close_log() -> void:
	if not GameState.dialogue_open:
		return
	GameState.dialogue_open = false
	AudioEngine.play_sfx("paper")
	_log_panel.visible = false


func has_choices() -> bool:
	return _log_choices.size() > 0


func select_log_choice(idx: int) -> bool:
	if not GameState.dialogue_open or idx < 0 or idx >= _log_choices.size():
		return false
	var ch: Dictionary = _log_choices[idx]
	AudioEngine.play_sfx("brass")
	if ch.has("action") and ch["action"] is Callable:
		(ch["action"] as Callable).call()
	else:
		close_log()
	return true
