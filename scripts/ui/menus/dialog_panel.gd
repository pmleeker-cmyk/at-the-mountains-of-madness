class_name DialogPanel
extends RefCounted
## The log panel: text found in the world, with optional numbered choices.
## It is drawn as a letter / dossier card docked at the bottom of the screen:
## title, a small tag line, the body text, then one choice per row with a
## numbered keycap on the left.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

const CARD_WIDTH := 680.0 # keeps body lines a comfortable reading length
const SLIDE_PX := 14.0 # how far the card rises as it fades in
const FADE_IN := 0.18
const FADE_OUT := 0.10

var ui: ModalsUI
var _log_dock: MarginContainer
var _log_panel: PanelContainer
var _log_style: StyleBoxFlat
var _log_title: Label
var _log_tag: Label
var _log_body_scroll: ScrollContainer
var _log_body: Label
var _log_choices_box: VBoxContainer
var _log_foot: HBoxContainer
var _log_hint: Label
var _log_whisper: Label
var _log_choices: Array = []
var _base_log_title: String = ""


var _choice_btns: Array[Button] = []
var _choice_caps: Array[Control] = []
var _choice_labels: Array[Label] = [] # the visible wording beside each keycap
var _raw_tag: String = "" # as passed in, before key hints are reworded
var _raw_body: String = ""
var _anim: Tween


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_log_panel() -> void:
	# The dock fills the screen and only positions the card: bottom centre,
	# growing upward as far as its text needs.
	_log_dock = MarginContainer.new()
	_log_dock.set_anchors_preset(Control.PRESET_FULL_RECT)
	_log_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_dock.add_theme_constant_override("margin_top", 24)
	_log_dock.add_theme_constant_override("margin_bottom", 28)
	ui.add_child(_log_dock)

	_log_panel = PanelContainer.new()
	_log_panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	_log_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_log_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_log_style = MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.11, 0.095, 0.075, 0.97))
	_log_panel.add_theme_stylebox_override("panel", _log_style)
	_log_panel.visible = false
	_log_dock.add_child(_log_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", MenuStyle.GAP)
	_log_panel.add_child(vb)

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	vb.add_child(head)
	_log_title = Label.new()
	_log_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(_log_title, "header", MenuStyle.COL_VELLUM)
	head.add_child(_log_title)

	_log_tag = Label.new()
	_log_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(_log_tag, "caption", MenuStyle.COL_BRASS)
	_log_tag.add_theme_font_override("font", EditorialType.spaced(1))
	_log_tag.uppercase = true
	head.add_child(_log_tag)

	vb.add_child(MenuStyle.divider())

	_log_body_scroll = ScrollContainer.new()
	_log_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_body_scroll.custom_minimum_size = Vector2(CARD_WIDTH - 48.0, 56.0)
	vb.add_child(_log_body_scroll)

	_log_body = Label.new()
	_log_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_body.add_theme_constant_override("line_spacing", 4)
	MenuStyle.style_label(_log_body, "body", MenuStyle.COL_VELLUM)
	_log_body_scroll.add_child(_log_body)

	_log_choices_box = VBoxContainer.new()
	_log_choices_box.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	vb.add_child(_log_choices_box)

	_log_foot = HBoxContainer.new()
	vb.add_child(_log_foot)
	_log_whisper = Label.new()
	_log_whisper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_label(_log_whisper, "caption", Color(MenuStyle.COL_FLARE_HI, 0.85))
	_log_whisper.visible = false
	_log_foot.add_child(_log_whisper)

	var foot_gap := Control.new()
	foot_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_foot.add_child(foot_gap)

	_log_hint = Label.new()
	_log_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MenuStyle.style_label(_log_hint, "caption", MenuStyle.COL_VELLUM_DIM)
	_log_foot.add_child(_log_hint)


func open_log(title: String, body: String, tag: String, choices: Array) -> void:
	var was_open := GameState.dialogue_open
	if not was_open:
		AudioEngine.play_sfx("paper")
	GameState.dialogue_open = true
	_base_log_title = title
	_log_title.text = title
	_raw_tag = tag
	_raw_body = body
	_log_tag.text = GameState.key_text(tag)
	_log_tag.visible = not tag.strip_edges().is_empty()
	var body_txt := GameState.key_text(body)
	_log_body.text = body_txt
	var vp := ui.get_viewport_rect().size if ui else Vector2(1280.0, 720.0)
	if vp.x <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := clampf(GameState.ui_text_scale, 1.0, 1.5)
	var card_w := minf(vp.x - 48.0, CARD_WIDTH * (1.0 + (s - 1.0) * 0.48))
	_log_panel.custom_minimum_size.x = card_w
	if _log_body_scroll:
		_log_body_scroll.scroll_vertical = 0
		_log_body_scroll.custom_minimum_size.x = card_w - 48.0
		# Size the scroll viewport to fit short notes tightly while capping long dossiers so 1280x720 never clips.
		var chars_per_line := maxf(38.0, 74.0 / s * (1.0 + (s - 1.0) * 0.48))
		var lines := 0
		for para in body_txt.split("\n"):
			lines += maxi(1, ceili(float(maxi(1, para.length())) / chars_per_line))
		var compact_150 := vp.y <= 760.0 and s >= 1.35
		var max_h := (165.0 if compact_150 else minf(vp.y * 0.28, 200.0)) if choices.size() > 0 else minf(vp.y * 0.42, 300.0)
		_log_body_scroll.custom_minimum_size.y = clampf(float(lines) * 23.0 * s + 12.0, 44.0, max_h)
	_log_choices = choices

	for c in _log_choices_box.get_children():
		_log_choices_box.remove_child(c)
		c.queue_free()
	_choice_btns.clear()
	_choice_caps.clear()
	_choice_labels.clear()

	for idx in range(choices.size()):
		_add_choice_row(idx)
	_log_choices_box.visible = choices.size() > 0
	_log_hint.visible = true
	_log_foot.visible = true
	_log_hint.text = close_hint()
	MenuStyle.apply_text_scale(_log_panel, s)

	_log_panel.visible = true
	_play_open(was_open)


## One choice: a full-width button with a numbered keycap and wrapped wording.
## Ordinary choices are brass-framed, "danger" ones crimson, and "subtle" ones
## (Leave / Back) frameless and dim.
func _add_choice_row(idx: int) -> void:
	var ch: Dictionary = _log_choices[idx]
	var danger := bool(ch.get("danger", false))
	var subtle := bool(ch.get("subtle", false)) and not danger

	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_log_choices_box.add_child(row)

	# The button fills the row and takes the click / controller highlight. Its
	# own text is kept ("[1] Label") but drawn invisibly; the keycap and label
	# on top of it are what the player reads, so long wording can wrap.
	var b := Button.new()
	b.text = _choice_text(idx)
	b.clip_text = true
	var clear := Color(0, 0, 0, 0)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(key, clear)
	var edge := MenuStyle.COL_BRASS_DIM
	var fill := Color(MenuStyle.COL_VELLUM, 0.04)
	var glow := MenuStyle.COL_BRASS
	var ink := MenuStyle.COL_VELLUM
	var cap_col := MenuStyle.COL_BRASS_HI
	if danger:
		edge = Color(MenuStyle.COL_CRIMSON, 0.75)
		fill = Color(MenuStyle.COL_CRIMSON, 0.10)
		glow = MenuStyle.COL_CRIMSON
		ink = MenuStyle.COL_FLARE_HI
		cap_col = MenuStyle.COL_FLARE_HI
	elif subtle:
		edge = clear
		fill = clear
		ink = Color(MenuStyle.COL_VELLUM, 0.72)
		cap_col = Color(MenuStyle.COL_BRASS, 0.7)
	b.add_theme_stylebox_override("normal", MenuStyle.btn_style(fill, edge))
	b.add_theme_stylebox_override("hover", MenuStyle.btn_style(Color(glow, 0.20), glow))
	b.add_theme_stylebox_override("pressed", MenuStyle.btn_style(Color(glow, 0.32), MenuStyle.COL_BRASS_HI))
	b.add_theme_stylebox_override("focus", MenuStyle.focus_style())
	var captured_idx := idx
	b.pressed.connect(func(): select_log_choice(captured_idx))
	row.add_child(b)
	_choice_btns.append(b)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	row.add_child(pad)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", MenuStyle.GAP)
	pad.add_child(line)

	var cap := MenuStyle.keycap(str(idx + 1), cap_col)
	cap.custom_minimum_size = Vector2(26, 0) # same width for 1-5 so labels line up
	cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cap.visible = not ui.focus.using_controller
	line.add_child(cap)
	_choice_caps.append(cap)

	var lbl := Label.new()
	lbl.text = _choice_wording(idx)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuStyle.style_label(lbl, "body", ink)
	line.add_child(lbl)
	_choice_labels.append(lbl)


## The wording of a choice with key names matched to the device in use.
func _choice_wording(idx: int) -> String:
	var lbl_txt := String(_log_choices[idx]["label"])
	if ui.psychosis.get_psychosis_tier() >= 3 and lbl_txt == "Step Back":
		lbl_txt = "Step Back (don't look)"
	return GameState.key_text(lbl_txt)


func _choice_text(idx: int) -> String:
	return "[%d] %s" % [idx + 1, _choice_wording(idx)]


## Fades the card in (rising slightly) when a dialog first opens. Game state is
## already updated by the time this runs; only the look is animated.
func _play_open(was_open: bool) -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	if was_open and _log_panel.modulate.a >= 0.99:
		_log_dock.position.y = 0.0
		return # one dialog replacing another: swap the text without a flourish
	_log_panel.modulate.a = 0.0
	_log_dock.position.y = SLIDE_PX
	_anim = ui.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim.tween_property(_log_panel, "modulate:a", 1.0, FADE_IN)
	_anim.tween_property(_log_dock, "position:y", 0.0, FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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
			if idx < _choice_caps.size() and is_instance_valid(_choice_caps[idx]):
				_choice_caps[idx].visible = not ui.focus.using_controller
			if idx < _choice_labels.size() and is_instance_valid(_choice_labels[idx]):
				_choice_labels[idx].text = _choice_wording(idx)


func close_hint() -> String:
	if GameState.dialogue_open and not _log_choices.is_empty():
		return ui.focus.hint("1–%d / Click · Esc to close" % _log_choices.size(), "▲▼ Choose · A Select · B Close")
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


func is_open() -> bool:
	return GameState.dialogue_open


func close_log() -> void:
	if not GameState.dialogue_open:
		return
	GameState.dialogue_open = false
	_log_choices = []
	if _log_hint:
		_log_hint.text = close_hint()
	AudioEngine.play_sfx("paper")
	if _anim and _anim.is_valid():
		_anim.kill()
	if not ui.is_inside_tree() or DisplayServer.get_name() == "headless":
		_hide_now()
		return
	# Quick fade out; the dialog already counts as closed for the game.
	_anim = ui.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim.tween_property(_log_panel, "modulate:a", 0.0, FADE_OUT)
	_anim.tween_callback(_hide_now)


func _hide_now() -> void:
	if GameState.dialogue_open:
		return # reopened while fading
	_log_panel.visible = false
	_log_panel.modulate.a = 1.0
	_log_dock.position.y = 0.0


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
