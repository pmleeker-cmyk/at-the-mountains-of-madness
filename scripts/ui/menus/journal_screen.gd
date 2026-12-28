class_name JournalScreen
extends RefCounted
## The Field Journal: status, notes, photographic plates, and settings with key rebinding.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _journal_overlay: ColorRect
var _journal_card: PanelContainer
var _journal_style: StyleBoxFlat
var _journal_head: Label
var _journal_close_btn: Button
var _journal_whisper: Label
var _tab_container: TabContainer
var _case_vbox: VBoxContainer
const CONTROLS_TAB := 3
const CASEBOARD_TAB := 4
var _scholar_vbox: VBoxContainer
const SCHOLAR_TAB := 5
var _status_label: Label
var _seals_label: Label
var _notes_vbox: VBoxContainer
var _notes_filter: String = "all" # "all", "bestiary", "mural"
var _plates_summary_lbl: Label
var _plates_vbox: VBoxContainer
var _vol_slider: HSlider
var _vol_label: Label
var _outline_slider: HSlider
var _outline_label: Label
var _brightness_slider: HSlider
var _brightness_label: Label
var _highlight_btns: Dictionary = {}
var _guide_status_lbl: Label
var _guide_replay_btn: Button
var _guide_skip_btn: Button
var _fx_shake_check: CheckBox
var _fx_roll_check: CheckBox
var _fx_chrom_check: CheckBox
var _fx_haptics_check: CheckBox
var _fx_advice_check: CheckBox
var _fx_steady_check: CheckBox
var _fx_hatch_check: CheckBox
var _fs_btn: Button
var _save_return_btn: Button
var _rebind_btns: Dictionary = {}
var _rebind_status_lbl: Label
var _listening_action: String = ""
var _archive_label: Label
var _base_journal_head: String = "FIELD JOURNAL"
## When opened from the Title Screen, lock the journal strictly to Settings & Controls.
var _title_settings_mode: bool = false
## The status page as it is drawn: rows of heading and value.
var _status_rows: GridContainer
var _seals_rule: Control
## Holds the one key hint on the Plates page (which key fires the flash).
var _plates_hint: HBoxContainer

const REBIND_IDLE_TEXT := "KEY & GAMEPAD BINDINGS  ·  select one to change it"


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _notify_bindings_changed() -> void:
	ui.refresh_hints()
	var mg := ui._main_game()
	if mg and mg.hud:
		mg.hud.refresh()


func handle_input(event: InputEvent) -> void:
	if _listening_action == "" or not GameState.journal_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if kc == KEY_ESCAPE:
			_listening_action = ""
			_refresh_rebind_buttons()
			ui.get_viewport().set_input_as_handled()
			return
		if kc != KEY_NONE:
			var clash := GameState.find_key_conflict(_listening_action, kc)
			if clash != "":
				# Keep listening: one key cannot drive two actions.
				AudioEngine.play_sfx("lamp_off", -6.0)
				if _rebind_status_lbl:
					_rebind_status_lbl.text = "[%s] is already used by '%s'  ·  press a different key  ·  [ESC] cancels" % [OS.get_keycode_string(kc).to_upper(), clash.to_upper()]
				ui.get_viewport().set_input_as_handled()
				return
			GameState.rebind_action_key(_listening_action, kc, true)
			AudioEngine.play_sfx("brass")
			_listening_action = ""
			_refresh_rebind_buttons()
			_notify_bindings_changed()
			ui.get_viewport().set_input_as_handled()
			return
	elif event is InputEventJoypadButton and event.pressed:
		var jev := event as InputEventJoypadButton
		if jev.button_index == JOY_BUTTON_START or jev.button_index == JOY_BUTTON_BACK:
			_listening_action = ""
			_refresh_rebind_buttons()
			ui.get_viewport().set_input_as_handled()
			return
		_apply_joy_rebind(int(jev.button_index))
		ui.get_viewport().set_input_as_handled()
		return
	elif GameState._is_trigger_event(event) and (event as InputEventJoypadMotion).axis_value >= 0.6:
		var tcode := GameState.JOY_TRIGGER_BASE + int((event as InputEventJoypadMotion).axis)
		_apply_joy_rebind(tcode)
		ui.get_viewport().set_input_as_handled()
		return


func _get_action_joy_code(action: String) -> int:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton:
				return int((ev as InputEventJoypadButton).button_index)
			if GameState._is_trigger_event(ev):
				return GameState.JOY_TRIGGER_BASE + int((ev as InputEventJoypadMotion).axis)
	return -1


func _apply_joy_rebind(code: int) -> void:
	var target_act := _listening_action
	var old_code := _get_action_joy_code(target_act)
	var clash_lbl := GameState.find_joy_conflict(target_act, code)
	var clash_act := ""
	if clash_lbl != "":
		for item in GameState.REBINDABLE_ACTIONS:
			var other: String = String(item["action"])
			if other == target_act:
				continue
			if _get_action_joy_code(other) == code:
				clash_act = other
				break
	# If the target action has no existing gamepad button to swap back, refuse the clash
	# so one gamepad button can never trigger two actions at once.
	if clash_act != "" and old_code < 0:
		AudioEngine.play_sfx("lamp_off", -6.0)
		if _rebind_status_lbl:
			_rebind_status_lbl.text = "[%s] is already used by '%s'  ·  press a free button  ·  [START / BACK] cancels" % [
				GameState.joy_code_label(code),
				clash_lbl.to_upper(),
			]
			_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		return
	GameState.rebind_action_joy_button(target_act, code, true)
	if clash_act != "" and old_code >= 0:
		GameState.rebind_action_joy_button(clash_act, old_code, true)
	AudioEngine.play_sfx("brass")
	_listening_action = ""
	_refresh_rebind_buttons()
	# Refresh HUD/menu hints before setting the swap confirmation so it is not overwritten.
	_notify_bindings_changed()
	if clash_act != "" and _rebind_status_lbl:
		_rebind_status_lbl.text = "SWAPPED [%s] WITH '%s' (NOW [%s])" % [
			GameState.joy_code_label(code),
			clash_lbl.to_upper(),
			GameState.joy_code_label(old_code),
		]
		_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VERDIGRIS)


func is_listening_for_rebind() -> bool:
	return _listening_action != "" and GameState.journal_open


func refresh_hints() -> void:
	if _journal_close_btn:
		_journal_close_btn.text = close_label()
	if GameState.journal_open:
		_refresh_journal_content()


func close_label() -> String:
	if _title_settings_mode:
		return ui.focus.hint("CLOSE [ESC]", "CLOSE [B]")
	return ui.focus.hint("CLOSE [%s]" % GameState.key_label("toggle_journal"), "CLOSE [B] · TABS [LB/RB]")


func focus_root() -> Control:
	return _journal_overlay


func default_focus() -> Control:
	if _title_settings_mode:
		return _vol_slider if _vol_slider else _journal_close_btn
	return _tab_container.get_tab_bar() if _tab_container else null


func step_tab(direction: int) -> void:
	if _title_settings_mode:
		return
	if _tab_container:
		_tab_container.current_tab = posmod(_tab_container.current_tab + direction, _tab_container.get_tab_count())
		AudioEngine.play_sfx("paper", -8.0)


## Right stick scrolls the open tab across any connected gamepad.
func update(delta: float) -> void:
	if not GameState.journal_open or _tab_container == null:
		return
	var push := 0.0
	for pad_id in Input.get_connected_joypads():
		var axis_val := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
		if absf(axis_val) >= 0.25:
			push = axis_val
			break
	if absf(push) < 0.25:
		return
	var scroll := _find_scroll(_tab_container.get_current_tab_control())
	if scroll:
		scroll.scroll_vertical += roundi(push * 620.0 * delta)


func _find_scroll(node: Node) -> ScrollContainer:
	if node == null or node is ScrollContainer:
		return node as ScrollContainer
	for child in node.get_children():
		var found := _find_scroll(child)
		if found:
			return found
	return null


func select_journal_tab(tab_idx: int) -> void:
	if _tab_container:
		if _title_settings_mode:
			_tab_container.current_tab = CONTROLS_TAB
		else:
			_tab_container.current_tab = clampi(tab_idx, 0, _tab_container.get_tab_count() - 1)


func get_displayed_plate_count() -> int:
	if not _plates_vbox:
		return 0
	var cnt := 0
	for c in _plates_vbox.get_children():
		if c is PanelContainer:
			cnt += 1
	return cnt


func begin_rebind_action(action: String) -> void:
	_listening_action = action
	AudioEngine.play_sfx("brass", -6.0)
	_refresh_rebind_buttons()


func _refresh_rebind_buttons() -> void:
	for item in GameState.REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		if _rebind_btns.has(act):
			var btn: Button = _rebind_btns[act]
			var listening := (_listening_action == act)
			btn.text = "PRESS KEY / PAD..." if listening else GameState.get_action_binding_label(act)
			MenuStyle.style_button(btn, listening, not listening and (GameState.custom_keybinds.has(act) or GameState.custom_joybinds.has(act)))
			_trim_button(btn)
	if _rebind_status_lbl:
		if _listening_action != "":
			var cancel_cue := "[START / BACK] cancels" if ui.focus.using_controller else "[ESC] cancels"
			_rebind_status_lbl.text = "LISTENING FOR '%s'  ·  press a key, pad button or trigger  ·  %s" % [_listening_action.to_upper(), cancel_cue]
			_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		else:
			_rebind_status_lbl.text = REBIND_IDLE_TEXT
			_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)


## The size of the journal card. It fills most of a 1280x720 screen so pages
## rarely need scrolling, and stays this size on larger screens.
const CARD_SIZE := Vector2(940, 584)
## The short names shown on the tabs, in tab order. The pages themselves keep
## their full names.
const TAB_TITLES: Array[String] = ["Status", "Field Notes", "Plates", "Controls", "Caseboard", "Scholar"]


func _build_journal() -> void:
	_journal_overlay = ColorRect.new()
	_journal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_overlay.color = Color(MenuStyle.COL_INK, 0.80)
	_journal_overlay.visible = false
	ui.add_child(_journal_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_overlay.add_child(center)

	_journal_card = PanelContainer.new()
	_journal_card.custom_minimum_size = CARD_SIZE
	_journal_style = MenuStyle.card_style()
	_journal_card.add_theme_stylebox_override("panel", _journal_style)
	center.add_child(_journal_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", MenuStyle.GAP)
	_journal_card.add_child(vb)

	# Header: the journal's name and date on the left, Close on the right.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", MenuStyle.PAD)
	vb.add_child(top)
	_journal_head = Label.new()
	_journal_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# If the line is ever too long it is cut short with "…" instead of running under Close.
	_journal_head.clip_text = true
	_journal_head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	MenuStyle.style_label(_journal_head, "body", MenuStyle.COL_BRASS_HI)
	top.add_child(_journal_head)

	_journal_close_btn = Button.new()
	_journal_close_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_subtle(_journal_close_btn)
	_journal_close_btn.pressed.connect(func(): toggle_journal(false))
	top.add_child(_journal_close_btn)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_tabs(_tab_container)
	vb.add_child(_tab_container)

	# Tab 1: Status & Seals
	var status_tab := VBoxContainer.new()
	status_tab.name = "Status & Seals"
	status_tab.add_theme_constant_override("separation", MenuStyle.GAP + 4)
	_tab_container.add_child(status_tab)

	# The status page is drawn as tidy rows; _status_label keeps the same words
	# as one block of plain text (not shown) for tests and screen readers.
	_status_rows = GridContainer.new()
	_status_rows.columns = 2
	_status_rows.add_theme_constant_override("h_separation", MenuStyle.PAD + 4)
	_status_rows.add_theme_constant_override("v_separation", MenuStyle.GAP)
	_status_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_tab.add_child(_status_rows)

	_status_label = Label.new()
	_status_label.visible = false
	status_tab.add_child(_status_label)

	_seals_rule = MenuStyle.divider()
	status_tab.add_child(_seals_rule)

	_seals_label = Label.new()
	MenuStyle.style_label(_seals_label, "body", MenuStyle.COL_VERDIGRIS)
	status_tab.add_child(_seals_label)

	# Tab 2: Field Notes
	var notes_scroll := ScrollContainer.new()
	notes_scroll.name = "Field Notes"
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_container.add_child(notes_scroll)
	_notes_vbox = VBoxContainer.new()
	_notes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_vbox.add_theme_constant_override("separation", MenuStyle.GAP)
	notes_scroll.add_child(_notes_vbox)

	# Tab 3: Photographic Plates (1931 Folding Bellows Flash Archive)
	var plates_tab := VBoxContainer.new()
	plates_tab.name = "Photographic Plates"
	plates_tab.add_theme_constant_override("separation", MenuStyle.GAP)
	_tab_container.add_child(plates_tab)

	var plates_head := HBoxContainer.new()
	plates_head.add_theme_constant_override("separation", MenuStyle.GAP)
	plates_tab.add_child(plates_head)
	_plates_summary_lbl = Label.new()
	_plates_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_label(_plates_summary_lbl, "caption", MenuStyle.COL_BRASS_HI)
	plates_head.add_child(_plates_summary_lbl)
	_plates_hint = HBoxContainer.new()
	plates_head.add_child(_plates_hint)
	plates_tab.add_child(MenuStyle.divider())

	var plates_scroll := ScrollContainer.new()
	plates_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plates_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	plates_tab.add_child(plates_scroll)
	_plates_vbox = VBoxContainer.new()
	_plates_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plates_vbox.add_theme_constant_override("separation", MenuStyle.GAP)
	plates_scroll.add_child(_plates_vbox)

	# Tab 4: Controls & Settings (Volume, Ink Outline Weight Slider & Rebindable Controls)
	var ctrl_scroll := ScrollContainer.new()
	ctrl_scroll.name = "Controls & Settings"
	ctrl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ctrl_scroll.follow_focus = true
	_tab_container.add_child(ctrl_scroll)

	var ctrl_tab := VBoxContainer.new()
	ctrl_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_tab.add_theme_constant_override("separation", MenuStyle.GAP)
	ctrl_scroll.add_child(ctrl_tab)

	var sliders_row := HBoxContainer.new()
	sliders_row.add_theme_constant_override("separation", MenuStyle.PAD + 8)
	ctrl_tab.add_child(sliders_row)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	vol_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sliders_row.add_child(vol_row)
	var vl := Label.new()
	vl.text = "VOLUME"
	MenuStyle.style_label(vl, "caption", MenuStyle.COL_BRASS_HI)
	vol_row.add_child(vl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.value = GameState.volume * 100.0
	_vol_slider.custom_minimum_size = Vector2(130, 20)
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MenuStyle.style_focus(_vol_slider)
	_vol_slider.value_changed.connect(func(v: float):
		GameState.volume = clampf(v / 100.0, 0.0, 1.0)
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		_vol_label.text = "%d%%" % roundi(v)
	)
	vol_row.add_child(_vol_slider)
	_vol_label = Label.new()
	_vol_label.custom_minimum_size = Vector2(40, 0)
	_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MenuStyle.style_label(_vol_label, "caption", MenuStyle.COL_VELLUM)
	_vol_label.text = "%d%%" % roundi(GameState.volume * 100.0)
	vol_row.add_child(_vol_label)

	var out_row := HBoxContainer.new()
	out_row.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	out_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sliders_row.add_child(out_row)
	var ol := Label.new()
	ol.text = "INK OUTLINE"
	MenuStyle.style_label(ol, "caption", MenuStyle.COL_BRASS_HI)
	out_row.add_child(ol)
	_outline_slider = HSlider.new()
	_outline_slider.min_value = 0.0
	_outline_slider.max_value = 150.0
	_outline_slider.step = 5.0
	_outline_slider.value = GameState.outline_scale * 100.0
	_outline_slider.custom_minimum_size = Vector2(136, 20)
	_outline_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outline_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MenuStyle.style_focus(_outline_slider)
	_outline_slider.value_changed.connect(func(v: float):
		GameState.set_outline_scale(v / 100.0)
		_outline_label.text = "%d%%" % roundi(v)
	)
	out_row.add_child(_outline_slider)
	_outline_label = Label.new()
	_outline_label.custom_minimum_size = Vector2(44, 0)
	_outline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MenuStyle.style_label(_outline_label, "caption", MenuStyle.COL_VELLUM)
	_outline_label.text = "%d%%" % roundi(GameState.outline_scale * 100.0)
	out_row.add_child(_outline_label)

	var bright_row := HBoxContainer.new()
	bright_row.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	bright_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_tab.add_child(bright_row)
	var bl := Label.new()
	bl.text = "BRIGHTNESS"
	MenuStyle.style_label(bl, "caption", MenuStyle.COL_BRASS_HI)
	bright_row.add_child(bl)
	_brightness_slider = HSlider.new()
	_brightness_slider.min_value = 50.0
	_brightness_slider.max_value = 160.0
	_brightness_slider.step = 5.0
	_brightness_slider.value = GameState.brightness * 100.0
	_brightness_slider.custom_minimum_size = Vector2(136, 20)
	_brightness_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brightness_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MenuStyle.style_focus(_brightness_slider)
	_brightness_slider.value_changed.connect(func(v: float):
		GameState.set_brightness(v / 100.0)
		_brightness_label.text = "%d%%" % roundi(v)
	)
	bright_row.add_child(_brightness_slider)
	_brightness_label = Label.new()
	_brightness_label.custom_minimum_size = Vector2(44, 0)
	_brightness_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MenuStyle.style_label(_brightness_label, "caption", MenuStyle.COL_VELLUM)
	_brightness_label.text = "%d%%" % roundi(GameState.brightness * 100.0)
	bright_row.add_child(_brightness_label)

	var hl_row := HBoxContainer.new()
	hl_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	hl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_tab.add_child(hl_row)
	var hll := Label.new()
	hll.text = "HIGHLIGHT DYER"
	MenuStyle.style_label(hll, "caption", MenuStyle.COL_BRASS_HI)
	hl_row.add_child(hll)
	_highlight_btns.clear()
	for mode_pair in [["off", "OFF"], ["subtle", "SUBTLE"], ["strong", "STRONG"]]:
		var m_key: String = String(mode_pair[0])
		var m_lbl: String = String(mode_pair[1])
		var hbtn := Button.new()
		hbtn.text = m_lbl
		hbtn.custom_minimum_size = Vector2(78, 28)
		hbtn.focus_mode = Control.FOCUS_ALL
		hbtn.pressed.connect(func():
			GameState.set_dyer_highlight(m_key)
			_refresh_highlight_buttons()
		)
		hl_row.add_child(hbtn)
		_highlight_btns[m_key] = hbtn
	_refresh_highlight_buttons()

	var guide_row := HBoxContainer.new()
	guide_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	guide_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_tab.add_child(guide_row)
	var g_lbl := Label.new()
	g_lbl.text = "GUIDED OPENING"
	MenuStyle.style_label(g_lbl, "caption", MenuStyle.COL_BRASS_HI)
	guide_row.add_child(g_lbl)
	_guide_status_lbl = Label.new()
	_guide_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_label(_guide_status_lbl, "caption", MenuStyle.COL_VELLUM_DIM)
	guide_row.add_child(_guide_status_lbl)
	_guide_replay_btn = Button.new()
	_guide_replay_btn.text = "REPLAY GUIDE"
	_guide_replay_btn.custom_minimum_size = Vector2(118, 28)
	_guide_replay_btn.focus_mode = Control.FOCUS_ALL
	MenuStyle.style_button(_guide_replay_btn)
	_guide_replay_btn.pressed.connect(func():
		AudioEngine.play_sfx("paper")
		GameState.replay_guided_opening()
		_refresh_settings_controls()
	)
	guide_row.add_child(_guide_replay_btn)
	_guide_skip_btn = Button.new()
	_guide_skip_btn.text = "SKIP GUIDE"
	_guide_skip_btn.custom_minimum_size = Vector2(104, 28)
	_guide_skip_btn.focus_mode = Control.FOCUS_ALL
	MenuStyle.style_button_subtle(_guide_skip_btn)
	_guide_skip_btn.pressed.connect(func():
		AudioEngine.play_sfx("paper", -4.0)
		GameState.skip_guided_opening()
		_refresh_settings_controls()
	)
	guide_row.add_child(_guide_skip_btn)

	var fx_grid := GridContainer.new()
	fx_grid.columns = 3
	fx_grid.add_theme_constant_override("h_separation", 16)
	fx_grid.add_theme_constant_override("v_separation", 6)
	ctrl_tab.add_child(fx_grid)

	_fx_shake_check = CheckBox.new()
	_fx_shake_check.text = "SCREEN SHAKE"
	_fx_shake_check.button_pressed = GameState.fx_screen_shake
	MenuStyle.style_checkbox(_fx_shake_check)
	_fx_shake_check.toggled.connect(func(v: bool):
		GameState.fx_screen_shake = v
		GameState.save_settings()
	)
	fx_grid.add_child(_fx_shake_check)

	_fx_roll_check = CheckBox.new()
	_fx_roll_check.text = "LOCK CAMERA ROLL"
	_fx_roll_check.button_pressed = GameState.fx_camera_roll_lock
	MenuStyle.style_checkbox(_fx_roll_check)
	_fx_roll_check.toggled.connect(func(v: bool):
		GameState.fx_camera_roll_lock = v
		GameState.save_settings()
	)
	fx_grid.add_child(_fx_roll_check)

	_fx_chrom_check = CheckBox.new()
	_fx_chrom_check.text = "CHROMATIC ABERRATION"
	_fx_chrom_check.button_pressed = GameState.fx_chromatic_aberration
	MenuStyle.style_checkbox(_fx_chrom_check)
	_fx_chrom_check.toggled.connect(func(v: bool):
		GameState.fx_chromatic_aberration = v
		GameState.save_settings()
	)
	fx_grid.add_child(_fx_chrom_check)

	_fx_hatch_check = CheckBox.new()
	_fx_hatch_check.text = "INK CROSS-HATCHING"
	_fx_hatch_check.button_pressed = GameState.fx_cross_hatch
	MenuStyle.style_checkbox(_fx_hatch_check)
	_fx_hatch_check.toggled.connect(func(v: bool):
		GameState.fx_cross_hatch = v
		GameState.save_settings()
	)
	fx_grid.add_child(_fx_hatch_check)

	_fx_haptics_check = CheckBox.new()
	_fx_haptics_check.text = "GAMEPAD HAPTICS"
	_fx_haptics_check.button_pressed = GameState.fx_haptics
	MenuStyle.style_checkbox(_fx_haptics_check)
	_fx_haptics_check.toggled.connect(func(v: bool):
		GameState.fx_haptics = v
		GameState.save_settings()
		if v:
			GameState.pulse_haptics(0.20, 0.25, 0.08)
	)
	fx_grid.add_child(_fx_haptics_check)

	_fx_advice_check = CheckBox.new()
	_fx_advice_check.text = "ALWAYS SHOW KEY ADVICE"
	_fx_advice_check.tooltip_text = "Off: a warning spells out its counter keys the first few times, then shows only the threat's name."
	_fx_advice_check.button_pressed = GameState.fx_full_advice
	MenuStyle.style_checkbox(_fx_advice_check)
	_fx_advice_check.toggled.connect(func(v: bool):
		GameState.fx_full_advice = v
		GameState.save_settings()
	)
	fx_grid.add_child(_fx_advice_check)

	_fx_steady_check = CheckBox.new()
	_fx_steady_check.text = "STEADY INSTRUMENTS"
	_fx_steady_check.tooltip_text = "On: disables unreliable low-Sanity HUD blips and phantom prints while keeping audio and world dread."
	_fx_steady_check.button_pressed = GameState.fx_steady_instruments
	MenuStyle.style_checkbox(_fx_steady_check)
	_fx_steady_check.toggled.connect(func(v: bool):
		GameState.fx_steady_instruments = v
		if v:
			GameState.phantom_blip_timer = 0.0
			GameState.phantom_blip_x = -1.0
			GameState.phantom_radio_freq = -1.0
		GameState.save_settings()
	)
	fx_grid.add_child(_fx_steady_check)

	var btn_bar := HBoxContainer.new()
	btn_bar.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	ctrl_tab.add_child(btn_bar)

	_fs_btn = Button.new()
	_fs_btn.text = "WINDOWED" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "FULLSCREEN"
	_fs_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(_fs_btn)
	_fs_btn.pressed.connect(func():
		var mode := DisplayServer.window_get_mode()
		var to_fs := mode != DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if to_fs else DisplayServer.WINDOW_MODE_WINDOWED)
		_fs_btn.text = "WINDOWED" if to_fs else "FULLSCREEN"
	)
	btn_bar.add_child(_fs_btn)

	var reset_binds_btn := Button.new()
	reset_binds_btn.text = "RESET DEFAULT BINDS"
	reset_binds_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(reset_binds_btn)
	reset_binds_btn.pressed.connect(func():
		_listening_action = ""
		AudioEngine.play_sfx("brass")
		GameState.reset_default_keybinds()
		_refresh_rebind_buttons()
		_notify_bindings_changed()
	)
	btn_bar.add_child(reset_binds_btn)

	var bar_gap := Control.new()
	bar_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_bar.add_child(bar_gap)

	_save_return_btn = Button.new()
	_save_return_btn.text = "SAVE & RETURN TO TITLE"
	_save_return_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(_save_return_btn)
	_save_return_btn.pressed.connect(func():
		if ui._main_game():
			ui._main_game().save_and_return_to_title()
	)
	btn_bar.add_child(_save_return_btn)

	ctrl_tab.add_child(MenuStyle.divider())

	_rebind_status_lbl = Label.new()
	_rebind_status_lbl.text = REBIND_IDLE_TEXT
	MenuStyle.style_label(_rebind_status_lbl, "caption", MenuStyle.COL_BRASS_HI)
	ctrl_tab.add_child(_rebind_status_lbl)

	var bind_grid := GridContainer.new()
	bind_grid.columns = 2
	bind_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_grid.add_theme_constant_override("h_separation", MenuStyle.PAD + 12)
	bind_grid.add_theme_constant_override("v_separation", MenuStyle.GAP_SM)
	ctrl_tab.add_child(bind_grid)

	_rebind_btns.clear()
	for item in GameState.REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", MenuStyle.GAP_SM)

		var al := Label.new()
		al.text = String(item["label"])
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MenuStyle.style_label(al, "caption", MenuStyle.COL_VELLUM)
		cell.add_child(al)

		var rb := Button.new()
		rb.custom_minimum_size = Vector2(190, 28)
		rb.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
		rb.clip_text = true
		rb.text = GameState.get_action_binding_label(act)
		MenuStyle.style_button(rb)
		_trim_button(rb)
		var captured_act: String = act
		rb.pressed.connect(func(): begin_rebind_action(captured_act))
		cell.add_child(rb)
		_rebind_btns[act] = rb
		bind_grid.add_child(cell)

	var stick_note := Label.new()
	stick_note.text = "Aiming: hold Flare or Charge, steer with the mouse, W/A/S/D or the right stick, release to throw."
	stick_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(stick_note, "caption", MenuStyle.COL_VELLUM_DIM)
	ctrl_tab.add_child(stick_note)

	# Tab 5: Caseboard (the campus investigation: leads, their steps and what has been packed)
	var case_scroll := ScrollContainer.new()
	case_scroll.name = "Caseboard"
	case_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	case_scroll.follow_focus = true
	_tab_container.add_child(case_scroll)
	_case_vbox = VBoxContainer.new()
	_case_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_case_vbox.add_theme_constant_override("separation", MenuStyle.GAP)
	case_scroll.add_child(_case_vbox)

	# Tab 6: Scholar (v5.0 Miskatonic Scholar Skills, Research XP, Gear Tiers & Faculty Commissions)
	var scholar_scroll := ScrollContainer.new()
	scholar_scroll.name = "Scholar"
	scholar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scholar_scroll.follow_focus = true
	_tab_container.add_child(scholar_scroll)
	_scholar_vbox = VBoxContainer.new()
	_scholar_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scholar_vbox.add_theme_constant_override("separation", MenuStyle.GAP)
	scholar_scroll.add_child(_scholar_vbox)

	# The pages keep their full names; the tabs show the short ones so all six fit.
	for i in range(mini(TAB_TITLES.size(), _tab_container.get_tab_count())):
		_tab_container.set_tab_title(i, TAB_TITLES[i])

	_journal_whisper = Label.new()
	_journal_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MenuStyle.style_label(_journal_whisper, "caption", Color(MenuStyle.COL_CRIMSON, 0.9))
	_journal_whisper.visible = false
	vb.add_child(_journal_whisper)

	vb.add_child(MenuStyle.divider())

	_archive_label = Label.new()
	_archive_label.clip_text = true
	_archive_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	MenuStyle.style_label(_archive_label, "caption", MenuStyle.COL_VELLUM_DIM)
	vb.add_child(_archive_label)


## Dresses the tab bar: flat tabs, a brass underline on the open one, and a
## plain page area with breathing room. No scroll arrows are needed because the
## short tab names all fit.
func _style_tabs(tabs: TabContainer) -> void:
	var page := StyleBoxFlat.new()
	page.bg_color = Color(0, 0, 0, 0)
	page.border_color = MenuStyle.COL_BRASS_DIM
	page.border_width_top = 1
	page.content_margin_left = 2
	page.content_margin_right = 2
	page.content_margin_top = MenuStyle.PAD - 4
	page.content_margin_bottom = MenuStyle.GAP_SM
	tabs.add_theme_stylebox_override("panel", page)
	tabs.add_theme_stylebox_override("tabbar_background", StyleBoxEmpty.new())

	var tab_off := StyleBoxFlat.new()
	tab_off.bg_color = Color(0, 0, 0, 0)
	tab_off.content_margin_left = 18
	tab_off.content_margin_right = 18
	tab_off.content_margin_top = 8
	tab_off.content_margin_bottom = 8
	var tab_hover := tab_off.duplicate() as StyleBoxFlat
	tab_hover.bg_color = Color(MenuStyle.COL_BRASS, 0.10)
	var tab_on := tab_off.duplicate() as StyleBoxFlat
	tab_on.bg_color = Color(MenuStyle.COL_BRASS, 0.14)
	tab_on.border_color = MenuStyle.COL_BRASS
	tab_on.border_width_bottom = 2
	tabs.add_theme_stylebox_override("tab_unselected", tab_off)
	tabs.add_theme_stylebox_override("tab_hovered", tab_hover)
	tabs.add_theme_stylebox_override("tab_selected", tab_on)
	tabs.add_theme_stylebox_override("tab_focus", MenuStyle.focus_style())
	tabs.add_theme_color_override("font_selected_color", MenuStyle.COL_VELLUM)
	tabs.add_theme_color_override("font_unselected_color", MenuStyle.COL_VELLUM_DIM)
	tabs.add_theme_color_override("font_hovered_color", MenuStyle.COL_BRASS_HI)
	tabs.add_theme_font_size_override("font_size", MenuStyle.FS_BODY)
	tabs.add_theme_constant_override("side_margin", 0)
	tabs.tab_alignment = TabBar.ALIGNMENT_LEFT


## Makes a binding button shorter than the shared button style, so fourteen of
## them fit on the Controls page without scrolling.
func _trim_button(btn: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := btn.get_theme_stylebox(state) as StyleBoxFlat
		if sb:
			sb.content_margin_top = 4
			sb.content_margin_bottom = 4


## A flat card for an entry inside a journal page: a hairline border and a
## slightly lighter fill, with no drop shadow (the journal itself has the shadow).
func _inner_card(border_col: Color, bg_col: Color = Color(MenuStyle.COL_VELLUM, 0.04)) -> StyleBoxFlat:
	var sb := MenuStyle.card_style(border_col, bg_col)
	sb.shadow_size = 0
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	return sb


## One row of the status page: a small brass heading and its value beside it.
func _add_status_row(heading: String, value: String) -> void:
	var key := Label.new()
	key.text = heading
	key.custom_minimum_size = Vector2(96, 0)
	MenuStyle.style_label(key, "caption", MenuStyle.COL_BRASS)
	_status_rows.add_child(key)
	var val := Label.new()
	val.text = GameState.key_text(value)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(val, "body", MenuStyle.COL_VELLUM)
	_status_rows.add_child(val)


func toggle_journal(force = null) -> void:
	var next: bool = (not GameState.journal_open) if force == null else bool(force)
	if next and (not GameState.started or GameState.ended):
		return
	if next != GameState.journal_open:
		AudioEngine.play_sfx("paper")
		if next and ui.psychosis.get_psychosis_tier() >= 2:
			AudioEngine.play_sfx("pipe_beckon", -22.0, 0.94)
	_title_settings_mode = false
	if _tab_container:
		_tab_container.tabs_visible = true
	if _archive_label:
		_archive_label.visible = true
	if not next:
		_listening_action = ""
	GameState.journal_open = next
	_journal_overlay.visible = next
	if next:
		ui.radio.toggle_radio(false)
		ui.rubbing.close_mural_rubbing()
		ui.star_lock.close_star_lock()
		ui.puzzle.close_puzzle()
		ui.dialog.close_log()
		# On campus the journal opens at the Caseboard: that is what the Professor is working from
		if GameState.chapter == 0 and force == null:
			_tab_container.current_tab = CASEBOARD_TAB
		if GameState.is_guided_active():
			_caseboard_selected_pin = "antarctica"
			_caseboard_confirm_pin = ""
		GameState.notify_guide_action("journal_open")
		_refresh_journal_content()


func open_settings_tab() -> void:
	if not GameState.started or GameState.ended:
		return
	toggle_journal(true)
	select_journal_tab(CONTROLS_TAB)


func open_title_settings() -> void:
	_title_settings_mode = true
	_listening_action = ""
	GameState.journal_open = true
	_journal_overlay.visible = true
	if _tab_container:
		_tab_container.tabs_visible = false
	if _archive_label:
		_archive_label.visible = false
	select_journal_tab(CONTROLS_TAB)
	_refresh_journal_content()


## The parchment map at the head of the Caseboard, once the Caseboard has been filled in.
func get_caseboard_map() -> CaseboardMap:
	for c in _case_vbox.get_children():
		if c is CaseboardMap and not c.is_queued_for_deletion():
			return c as CaseboardMap
	return null


## Text of the Caseboard as shown (for tests and screen readers).
func get_caseboard_text() -> String:
	var parts: Array[String] = []
	for lbl in _case_vbox.find_children("*", "Label", true, false):
		parts.append((lbl as Label).text)
	var case_map := get_caseboard_map()
	if case_map:
		parts.append(case_map.describe())
	return "\n".join(parts)


const CaseboardMapCanvasScript := preload("res://scripts/ui/menus/caseboard_map_canvas.gd")
var _caseboard_selected_pin: String = "antarctica"
var _caseboard_depart_btn: Button = null
var _caseboard_confirm_panel: PanelContainer = null
var _caseboard_confirm_pin: String = ""


func get_caseboard_map_summary() -> Dictionary:
	for c in _case_vbox.get_children():
		if c.has_method("get_map_summary"):
			return c.call("get_map_summary")
	return {}


func is_caseboard_confirm_open() -> bool:
	return _caseboard_confirm_panel != null and is_instance_valid(_caseboard_confirm_panel) and _caseboard_confirm_panel.visible


func depart_from_caseboard_pin(pin_id: String = "", confirmed: bool = false) -> bool:
	var target := pin_id if pin_id != "" else _caseboard_selected_pin
	var mg := ui._main_game()
	if mg == null or GameState.chapter != 0 or not GameState.started:
		return false
	# Stage 2: While guided opening is active, non-Antarctica ("Later") destinations ask for confirmation
	if GameState.is_guided_active() and target != "antarctica":
		if not confirmed:
			_caseboard_selected_pin = target
			_caseboard_confirm_pin = target
			_refresh_caseboard()
			return false
		GameState.skip_guided_opening()
	_caseboard_confirm_pin = ""
	toggle_journal(false)
	match target:
		"antarctica":
			mg.launch_antarctic_expedition()
		"miskatonic":
			mg.start_miskatonic_university()
		"innsmouth":
			mg.launch_innsmouth_expedition()
		"dunwich":
			mg.launch_dunwich_expedition()
		"hyperborea":
			mg.launch_hyperborea_expedition()
		"stregoicavar":
			mg.launch_stregoicavar_expedition()
		_:
			return false
	return true


func _on_caseboard_pin_selected(pin_id: String) -> void:
	_caseboard_selected_pin = pin_id
	if _caseboard_confirm_pin != "" and _caseboard_confirm_pin != pin_id:
		_caseboard_confirm_pin = ""
		if _caseboard_confirm_panel != null and is_instance_valid(_caseboard_confirm_panel):
			_caseboard_confirm_panel.visible = false
	if _caseboard_depart_btn != null and is_instance_valid(_caseboard_depart_btn):
		var guide_on := GameState.is_guided_active()
		var labels := {
			"antarctica": "DEPART FOR ANTARCTICA (CH. I · START HERE)" if guide_on else "DEPART FOR ANTARCTICA (CH. I · ROSS ICE BARRIER)",
			"miskatonic": "BEGIN CAMPUS BLACKOUT (CH. IV · LATER)" if guide_on else "BEGIN CAMPUS BLACKOUT (CH. IV · MISKATONIC)",
			"innsmouth": "DEPART FOR INNSMOUTH (CH. V · LATER)" if guide_on else "DEPART FOR INNSMOUTH (CH. V · DEVIL'S REEF)",
			"dunwich": "DEPART FOR DUNWICH (CH. VI · LATER)" if guide_on else "DEPART FOR DUNWICH (CH. VI · SENTINEL HILL)",
			"hyperborea": "DEPART FOR COMMORIOM (CH. VII · LATER)" if guide_on else "DEPART FOR COMMORIOM (CH. VII · C. A. SMITH)",
			"stregoicavar": "DEPART FOR STREGOICAVAR (CH. VIII · LATER)" if guide_on else "DEPART FOR STREGOICAVAR (CH. VIII · R. E. HOWARD)",
		}
		_caseboard_depart_btn.text = String(labels.get(pin_id, "DEPART ON EXPEDITION"))


func _refresh_caseboard() -> void:
	for c in _case_vbox.get_children():
		_case_vbox.remove_child(c)
		c.queue_free()
	_caseboard_depart_btn = null
	_caseboard_confirm_panel = null
	var board := GameState.get_campus_caseboard()
	var closed := 0
	for lead in board:
		if String(lead["status"]) == "CLOSED":
			closed += 1
	var head := Label.new()
	head.text = "INVESTIGATION NOTES · AUTUMN TERM 1931 · %d OF %d LEADS CLOSED" % [closed, board.size()]
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_label(head, "caption", MenuStyle.COL_BRASS_HI)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", MenuStyle.GAP)
	head_row.add_child(head)
	if GameState.chapter == 0:
		# How to pick a destination, said once and quietly, beside the heading
		var pick_hint := Label.new()
		pick_hint.text = ui.focus.hint("Click a card to choose a destination", "Highlight the board, then LEFT / RIGHT to choose")
		MenuStyle.style_label(pick_hint, "micro", MenuStyle.COL_VELLUM_DIM)
		head_row.add_child(pick_hint)
	_case_vbox.add_child(head_row)
	var map_canvas: Control = CaseboardMapCanvasScript.new()
	map_canvas.call("refresh_from_state")
	map_canvas.call("select_node", _caseboard_selected_pin)
	map_canvas.connect("node_selected", _on_caseboard_pin_selected)
	_case_vbox.add_child(map_canvas)
	if GameState.chapter == 0:
		# The one main action of the page sits directly under the board it belongs to.
		_caseboard_depart_btn = Button.new()
		_caseboard_depart_btn.text = "DEPART FOR ANTARCTICA (CH. I · START HERE)"
		_caseboard_depart_btn.add_theme_font_size_override("font_size", MenuStyle.FS_BODY)
		MenuStyle.style_button_primary(_caseboard_depart_btn)
		_caseboard_depart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_caseboard_depart_btn.pressed.connect(func(): depart_from_caseboard_pin(_caseboard_selected_pin))
		_case_vbox.add_child(_caseboard_depart_btn)
		_on_caseboard_pin_selected(_caseboard_selected_pin)

		# Stage 2: confirmation card when choosing a "Later" destination while Guided Opening is active
		if _caseboard_confirm_pin != "" and GameState.is_guided_active():
			var pin_names := {
				"miskatonic": "Arkham Blackout (Ch. IV)",
				"innsmouth": "Innsmouth (Ch. V)",
				"dunwich": "Dunwich (Ch. VI)",
				"hyperborea": "Commoriom (Ch. VII)",
				"stregoicavar": "Stregoicavar (Ch. VIII)",
			}
			_caseboard_confirm_panel = PanelContainer.new()
			_caseboard_confirm_panel.add_theme_stylebox_override("panel", _inner_card(MenuStyle.COL_FLARE_HI))
			_caseboard_confirm_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cf_vb := VBoxContainer.new()
			cf_vb.add_theme_constant_override("separation", MenuStyle.GAP_SM)
			_caseboard_confirm_panel.add_child(cf_vb)
			var cf_lbl := Label.new()
			cf_lbl.text = "Antarctica (Ch. I) is the recommended guided start. Depart for %s anyway?" % String(pin_names.get(_caseboard_confirm_pin, _caseboard_confirm_pin.capitalize()))
			cf_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			MenuStyle.style_label(cf_lbl, "body", MenuStyle.COL_VELLUM)
			cf_vb.add_child(cf_lbl)
			var cf_row := HBoxContainer.new()
			cf_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
			cf_vb.add_child(cf_row)
			var btn_ant := Button.new()
			btn_ant.text = "SELECT ANTARCTICA (START HERE)"
			btn_ant.focus_mode = Control.FOCUS_ALL
			MenuStyle.style_button_primary(btn_ant)
			btn_ant.pressed.connect(func():
				_caseboard_confirm_pin = ""
				_caseboard_selected_pin = "antarctica"
				_refresh_caseboard()
			)
			cf_row.add_child(btn_ant)
			var btn_go := Button.new()
			btn_go.text = "DEPART ANYWAY"
			btn_go.focus_mode = Control.FOCUS_ALL
			MenuStyle.style_button(btn_go, true)
			var cap_pin := _caseboard_confirm_pin
			btn_go.pressed.connect(func(): depart_from_caseboard_pin(cap_pin, true))
			cf_row.add_child(btn_go)
			_case_vbox.add_child(_caseboard_confirm_panel)

		var next := GameState.next_campus_lead()
		var next_row := HBoxContainer.new()
		next_row.add_theme_constant_override("separation", MenuStyle.GAP)
		var ready_depart := GameState.is_campus_departure_ready()
		next_row.add_child(MenuStyle.pill("READY" if ready_depart else "NEXT", MenuStyle.COL_VERDIGRIS if ready_depart else MenuStyle.COL_BRASS_HI))
		var nl := Label.new()
		if next.is_empty():
			nl.text = "Every lead is closed. Depart from the Study door when you are ready."
		elif ready_depart and bool(next.get("optional", false)):
			var rew := String(next.get("reward", ""))
			nl.text = "Ready to depart for Antarctica! Optional preparation: %s%s" % [String(next["text"]), (" (%s)" % rew) if rew != "" else ""]
		else:
			nl.text = String(next["text"])
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(nl, "body", MenuStyle.COL_VELLUM)
		next_row.add_child(nl)
		_case_vbox.add_child(next_row)

	_case_vbox.add_child(MenuStyle.divider())

	# The parchment map: the three rooms, where you stand, and twine to where each lead points
	var case_map := CaseboardMap.new()
	_case_vbox.add_child(case_map)
	case_map.refresh()

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", MenuStyle.GAP)
	grid.add_theme_constant_override("v_separation", MenuStyle.GAP)
	_case_vbox.add_child(grid)
	for lead in board:
		var status := String(lead["status"])
		var is_opt := bool(lead.get("optional", false))
		var col := MenuStyle.COL_VERDIGRIS if status == "CLOSED" else (MenuStyle.COL_BRASS_HI if status == "IN HAND" else MenuStyle.COL_BRASS)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _inner_card(Color(col, 0.55)))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var th := Label.new()
		var opt_tag := "  ·  OPTIONAL PREPARATION" if is_opt else ""
		th.text = "%s   [%s]%s" % [String(lead["title"]), status, opt_tag]
		th.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		th.custom_minimum_size.x = 240.0
		MenuStyle.style_label(th, "caption", col)
		cv.add_child(th)
		var rm := Label.new()
		rm.text = String(lead["room"])
		MenuStyle.style_label(rm, "micro", MenuStyle.COL_VELLUM_DIM)
		cv.add_child(rm)
		var rew_txt := String(lead.get("reward", ""))
		if rew_txt != "":
			var rwl := Label.new()
			rwl.text = rew_txt
			rwl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rwl.custom_minimum_size.x = 240.0
			MenuStyle.style_label(rwl, "micro", MenuStyle.COL_BRASS_HI)
			cv.add_child(rwl)
		var sm := Label.new()
		sm.text = String(lead["summary"])
		sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sm.custom_minimum_size.x = 240.0
		MenuStyle.style_label(sm, "caption", MenuStyle.COL_VELLUM)
		cv.add_child(sm)
		for st in lead["steps"]:
			var sl := Label.new()
			var done := bool(st["done"])
			sl.text = ("✓  " if done else "·   ") + String(st["text"])
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.custom_minimum_size.x = 240.0
			MenuStyle.style_label(sl, "caption", MenuStyle.COL_VERDIGRIS if done else MenuStyle.COL_VELLUM_DIM)
			cv.add_child(sl)
		grid.add_child(card)

	# v5.2: Playable Caseboard Deductions (Red-String Hypotheses)
	_case_vbox.add_child(MenuStyle.divider())
	var hyp_hdr := Label.new()
	hyp_hdr.text = "SCHOLARLY HYPOTHESES (RED-STRING DEDUCTIONS · %d / %d PROVEN)" % [
		GameState.hypotheses_solved.size(), GameState.ScholarRPGScript.CASEBOARD_HYPOTHESES.size()
	]
	MenuStyle.style_label(hyp_hdr, "caption", MenuStyle.COL_BRASS_HI)
	_case_vbox.add_child(hyp_hdr)
	for h in GameState.ScholarRPGScript.CASEBOARD_HYPOTHESES:
		var hid := String(h["id"])
		var solved := GameState.hypotheses_solved.has(hid)
		var ready := GameState.can_deduce_hypothesis(hid)
		var hrow := HBoxContainer.new()
		hrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_theme_constant_override("separation", MenuStyle.GAP)
		var hcol := VBoxContainer.new()
		hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ht := Label.new()
		ht.text = "%s   [%s]" % [String(h["title"]), "PROVEN" if solved else ("READY TO LINK" if ready else "INCOMPLETE")]
		MenuStyle.style_label(ht, "body", MenuStyle.COL_VERDIGRIS if solved else (MenuStyle.COL_BRASS_HI if ready else MenuStyle.COL_VELLUM_DIM))
		hcol.add_child(ht)
		var clues: Array = h.get("clues", [])
		var clabels: Array = h.get("clue_labels", [])
		var parts: PackedStringArray = []
		for ci in range(clues.size()):
			var ok_c := GameState.has_hypothesis_clue(String(clues[ci]))
			var clbl := String(clabels[ci]) if ci < clabels.size() else String(clues[ci])
			parts.append(("[✓] " if ok_c else "[ ] ") + clbl)
		var hs := Label.new()
		hs.text = "%s\n%s" % ["  +  ".join(parts), String(h["summary"])]
		hs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(hs, "caption", MenuStyle.COL_VELLUM)
		hcol.add_child(hs)
		hrow.add_child(hcol)
		var hbtn := Button.new()
		hbtn.text = "PROVEN" if solved else "LINK & DEDUCE"
		hbtn.disabled = solved or not ready
		if ready and not solved:
			MenuStyle.style_button_primary(hbtn)
		else:
			MenuStyle.style_button_subtle(hbtn)
		hbtn.pressed.connect(func():
			if GameState.deduce_hypothesis(hid):
				_refresh_journal_content()
		)
		hrow.add_child(hbtn)
		_case_vbox.add_child(hrow)

	var packed := Label.new()
	packed.text = GameState.get_campus_prep_summary()
	packed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(packed, "caption", MenuStyle.COL_BRASS_HI)
	_case_vbox.add_child(packed)

	var has_bib := (not GameState.weird_tales_read.is_empty()) or bool(GameState.letters_received.get("circle_providence", false)) or bool(GameState.letters_received.get("circle_auburn", false)) or bool(GameState.letters_received.get("circle_cross_plains", false))
	if has_bib:
		var bib_panel := PanelContainer.new()
		bib_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bib_panel.add_theme_stylebox_override("panel", _inner_card(MenuStyle.COL_BRASS_DIM))
		var bib_lbl := Label.new()
		bib_lbl.text = WeirdTalesArchive.format_bibliography(GameState.weird_tales_read, GameState.letters_received)
		bib_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(bib_lbl, "caption", MenuStyle.COL_VELLUM)
		bib_panel.add_child(bib_lbl)
		_case_vbox.add_child(bib_panel)

	var atlas_panel := PanelContainer.new()
	atlas_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atlas_panel.add_theme_stylebox_override("panel", _inner_card(MenuStyle.COL_BRASS_DIM))
	var atlas_lbl := Label.new()
	atlas_lbl.text = MiskatonicCurios.format_expedition_atlas(GameState.load_archive())
	atlas_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(atlas_lbl, "caption", MenuStyle.COL_VELLUM)
	atlas_panel.add_child(atlas_lbl)
	_case_vbox.add_child(atlas_panel)


func _refresh_highlight_buttons() -> void:
	for m_key in _highlight_btns.keys():
		var hbtn: Button = _highlight_btns[m_key]
		if not is_instance_valid(hbtn):
			continue
		if String(m_key) == GameState.dyer_highlight:
			MenuStyle.style_button_primary(hbtn)
		else:
			MenuStyle.style_button_subtle(hbtn)


func _refresh_settings_controls() -> void:
	if _vol_slider and _vol_label:
		_vol_slider.set_value_no_signal(GameState.volume * 100.0)
		_vol_label.text = "%d%%" % roundi(GameState.volume * 100.0)
	if _fs_btn:
		_fs_btn.text = "WINDOWED" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "FULLSCREEN"
	if _save_return_btn:
		_save_return_btn.visible = (not _title_settings_mode) and GameState.started and not GameState.ended
	if _outline_slider and _outline_label:
		_outline_slider.set_value_no_signal(GameState.outline_scale * 100.0)
		_outline_label.text = "%d%%" % roundi(GameState.outline_scale * 100.0)
	if _brightness_slider and _brightness_label:
		_brightness_slider.set_value_no_signal(GameState.brightness * 100.0)
		_brightness_label.text = "%d%%" % roundi(GameState.brightness * 100.0)
	_refresh_highlight_buttons()
	if _guide_status_lbl:
		if GameState.is_guided_active():
			_guide_status_lbl.text = "Active"
			_guide_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		else:
			_guide_status_lbl.text = "Completed"
			_guide_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM_DIM)
	if _guide_skip_btn:
		_guide_skip_btn.visible = GameState.is_guided_active()
	if _guide_replay_btn:
		_guide_replay_btn.text = "RESTART GUIDE" if GameState.is_guided_active() else "REPLAY GUIDE"
	if _fx_shake_check:
		_fx_shake_check.set_pressed_no_signal(GameState.fx_screen_shake)
	if _fx_roll_check:
		_fx_roll_check.set_pressed_no_signal(GameState.fx_camera_roll_lock)
	if _fx_chrom_check:
		_fx_chrom_check.set_pressed_no_signal(GameState.fx_chromatic_aberration)
	if _fx_hatch_check:
		_fx_hatch_check.set_pressed_no_signal(GameState.fx_cross_hatch)
	if _fx_haptics_check:
		_fx_haptics_check.set_pressed_no_signal(GameState.fx_haptics)
	if _fx_advice_check:
		_fx_advice_check.set_pressed_no_signal(GameState.fx_full_advice)
	if _fx_steady_check:
		_fx_steady_check.set_pressed_no_signal(GameState.fx_steady_instruments)
	_refresh_rebind_buttons()


func _refresh_journal_content() -> void:
	if _journal_close_btn:
		_journal_close_btn.text = close_label()
	if _title_settings_mode:
		_base_journal_head = "SETTINGS & CONTROLS"
		_journal_head.text = _base_journal_head
		if _tab_container:
			_tab_container.current_tab = CONTROLS_TAB
		_refresh_settings_controls()
		return
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_tag := (" · " + " + ".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	_base_journal_head = "FIELD JOURNAL · %s · %s%s" % [GameState.get_world_date_label(), d_lbl, mut_tag]
	_journal_head.text = _base_journal_head
	var stealth_txt := "LOW ARCH" if GameState.in_low_tunnel else ("CONCEALED" if GameState.hidden_full else ("ALCOVE" if GameState.hidden else "EXPOSED"))
	var lit_b := 0
	for b in GameState.beacons:
		if b["lit"]:
			lit_b += 1
	var att_p := 0
	for p in GameState.survey_pylons:
		if bool(p["attuned"]):
			att_p += 1
	var obj := "Murals: %d / 3" % GameState.murals_decoded.size()
	if GameState.chapter == 0:
		obj = "Autumn Term · Campus Leads"
	elif GameState.chapter == 8:
		obj = "Stregoicavar · Midnight Watch (%.0fs)" % maxf(0.0, GameState.stregoicavar_midnight_timer)
	elif GameState.chapter == 7:
		obj = "Commoriom · Eibon Threshold"
	elif GameState.chapter == 6:
		obj = GameState.dunwich_hud_status
	elif GameState.chapter == 5:
		obj = GameState.innsmouth_hud_status
	elif GameState.chapter == 4:
		obj = "Campus Wards: %d / 3" % lit_b
	elif GameState.chapter == 3:
		obj = "Astral Pylons: %d / 3" % att_p
	elif GameState.chapter == 2:
		obj = "Beacons: %d / 3" % lit_b
	var pick_lbl := "Tempered Ice Pick" if (GameState.has_pickaxe and GameState.pick_tempered) else ("Ice Pick" if GameState.has_pickaxe else "Fists")
	var goal_text := String(GameState.current_objective().get("text", "—"))
	var pack_parts: Array[String] = ["Flares %d / 5" % GameState.flares, "Flasks %d" % GameState.flasks, "Charges %d" % GameState.charges, "Flashbulbs [V] %d" % GameState.flashbulbs]
	if GameState.thermite_flares > 0:
		pack_parts.append("Thermite %d" % GameState.thermite_flares)
	# The same facts twice: once as plain text (kept for tests and screen
	# readers), once as the tidy rows the player actually sees.
	var rows: Array = []
	_status_label.text = "GOAL          %s\n\nYOU            Heat %d%%   ·   Sanity %d%%   ·   Insight %d%%   ·   Lamp %d%%\nPACK          %s\nPROGRESS   %s   ·   Tool: %s   ·   %s" % [
		goal_text,
		roundi(GameState.heat), roundi(GameState.sanity), roundi(GameState.insight), roundi(GameState.battery),
		"   ·   ".join(pack_parts),
		obj, pick_lbl, stealth_txt.capitalize(),
	]
	rows = [
		["GOAL", goal_text],
		["VITALS", "Heat %d%%   ·   Sanity %d%%   ·   Insight %d%%   ·   Lamp %d%%" % [roundi(GameState.heat), roundi(GameState.sanity), roundi(GameState.insight), roundi(GameState.battery)]],
		["PACK", "   ·   ".join(pack_parts)],
		["PROGRESS", obj],
		["TOOL", pick_lbl],
		["COVER", stealth_txt.capitalize()],
	]
	if GameState.chapter == 0:
		# Campus is calm: no survival readings here, only the term's work
		var room_name := String(GameState.CAMPUS_ROOMS.get(GameState.campus_room, GameState.CAMPUS_ROOMS["study"])["name"]).capitalize()
		_status_label.text = "GOAL          %s\n\nYOU ARE IN   %s, Miskatonic University\nPROGRESS   %s\n\n%s" % [goal_text, room_name, obj, GameState.get_campus_prep_summary()]
		rows = [
			["GOAL", goal_text],
			["LOCATION", "%s, Miskatonic University" % room_name],
			["PROGRESS", obj],
			["PACKED", GameState.get_campus_prep_summary()],
		]
	_status_label.text = GameState.key_text(_status_label.text)
	for c in _status_rows.get_children():
		_status_rows.remove_child(c)
		c.queue_free()
	for r in rows:
		_add_status_row(String(r[0]), String(r[1]))
	var rom := ["I", "II", "III"]
	var s_parts: Array[String] = []
	for i in range(3):
		var g: String = GameState.known_glyphs[i]
		s_parts.append("%s  %s" % [rom[i], g if g != "" else "???"])
	_seals_label.text = "STAR LOCK SEALS      " + "   ·   ".join(s_parts)
	# Star Lock seals belong to Chapter I's Antarctic vault only.
	_seals_label.visible = GameState.chapter == 1
	_seals_rule.visible = GameState.chapter == 1

	_refresh_settings_controls()

	_refresh_caseboard()
	_refresh_scholar()

	for c in _notes_vbox.get_children():
		c.queue_free()

	# Field Notes filter & Bestiary catalog counter
	var bestiary_total: int = GameState.CosmicHorrorPackScript.FIELD_BESTIARY.size()
	var bestiary_found: int = 0
	for jn in GameState.journal_notes:
		if String(jn.get("kind", "")) == "bestiary" or String(jn.get("id", "")).begins_with("bestiary_"):
			bestiary_found += 1
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	var filter_specs := [
		["all", "ALL NOTES (%d)" % GameState.journal_notes.size()],
		["bestiary", "BESTIARY (%d / %d)" % [bestiary_found, bestiary_total]],
		["mural", "MURALS"],
	]
	for fspec in filter_specs:
		var fid: String = String(fspec[0])
		var fbtn := Button.new()
		fbtn.text = String(fspec[1])
		fbtn.add_theme_font_size_override("font_size", MenuStyle.FS_MICRO)
		if _notes_filter == fid:
			MenuStyle.style_button_primary(fbtn)
		else:
			MenuStyle.style_button_subtle(fbtn)
		_trim_button(fbtn)
		fbtn.pressed.connect(func():
			_notes_filter = fid
			AudioEngine.play_sfx("paper", -8.0)
			_refresh_journal_content()
		)
		filter_row.add_child(fbtn)
	_notes_vbox.add_child(filter_row)

	# At Tier 2–3 Sanity, inject a subtle phantom entry written "in your own handwriting"
	var tier := ui.psychosis.get_psychosis_tier()
	ui.psychosis._phantom_note_present = tier >= 2 and not GameState.fx_steady_instruments
	if ui.psychosis._phantom_note_present and _notes_filter == "all":
		var pp := PanelContainer.new()
		pp.add_theme_stylebox_override("panel", _inner_card(MenuStyle.COL_CRIMSON, Color(0.10, 0.04, 0.04, 0.92)))
		var pvb := VBoxContainer.new()
		pvb.add_theme_constant_override("separation", MenuStyle.GAP_SM)
		pp.add_child(pvb)
		var ph := Label.new()
		ph.text = "UNCATALOGED ENTRY  [HANDWRITING MATCHES YOUR OWN]"
		MenuStyle.style_label(ph, "caption", MenuStyle.COL_FLARE_HI)
		pvb.add_child(ph)
		var pb := Label.new()
		var p_idx := GameState.hash_seed(GameState.seed_code) % MenuPsychosis.PHANTOM_NOTES.size()
		pb.text = MenuPsychosis.PHANTOM_NOTES[p_idx]
		pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(pb, "body", Color(0.92, 0.78, 0.74, 0.92))
		pvb.add_child(pb)
		_notes_vbox.add_child(pp)

	var filtered_notes: Array = []
	for n in GameState.journal_notes:
		var nk := String(n.get("kind", ""))
		var nid := String(n.get("id", ""))
		if _notes_filter == "all":
			filtered_notes.append(n)
		elif _notes_filter == "bestiary" and (nk == "bestiary" or nid.begins_with("bestiary_")):
			filtered_notes.append(n)
		elif _notes_filter == "mural" and nk == "mural":
			filtered_notes.append(n)

	if filtered_notes.is_empty() and not (ui.psychosis._phantom_note_present and _notes_filter == "all"):
		var empty := Label.new()
		if _notes_filter == "bestiary":
			empty.text = "No Mythos threats cataloged yet (%d / %d). Encounter or photograph entities to record counterplay notes." % [bestiary_found, bestiary_total]
		elif _notes_filter == "mural":
			empty.text = "No Elder mural transcriptions recorded yet."
		else:
			empty.text = "No expedition notes or mural transcriptions recorded yet."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(empty, "body", MenuStyle.COL_VELLUM_DIM)
		_notes_vbox.add_child(empty)
	else:
		for n in filtered_notes:
			var p := PanelContainer.new()
			var nkind := String(n["kind"])
			var bcol := MenuStyle.COL_VERDIGRIS if nkind == "mural" else (MenuStyle.COL_VELLUM_DIM if nkind == "photo" else MenuStyle.COL_BRASS)
			p.add_theme_stylebox_override("panel", _inner_card(Color(bcol, 0.55)))
			var nv := VBoxContainer.new()
			nv.add_theme_constant_override("separation", MenuStyle.GAP_SM)
			p.add_child(nv)
			var nrow := HBoxContainer.new()
			nrow.add_theme_constant_override("separation", MenuStyle.GAP)
			nv.add_child(nrow)
			var nh := Label.new()
			nh.text = String(n["title"])
			nh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nh.clip_text = true
			nh.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			MenuStyle.style_label(nh, "caption", MenuStyle.COL_BRASS_HI if nkind != "mural" else MenuStyle.COL_VERDIGRIS)
			nrow.add_child(nh)
			if String(n["tag"]) != "":
				nrow.add_child(MenuStyle.pill(String(n["tag"]).to_upper(), bcol))
			var nb := Label.new()
			nb.text = GameState.key_text(String(n["text"]))
			nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			MenuStyle.style_label(nb, "body", MenuStyle.COL_VELLUM)
			nv.add_child(nb)
			_notes_vbox.add_child(p)

	var arch := GameState.load_archive()
	var plates: Array = arch.get("plates", [])
	if _plates_summary_lbl:
		_plates_summary_lbl.text = "SILVER-GELATIN ARCHIVE  ·  %d / %d PLATES EXPOSED" % [plates.size(), GameState.PLATES_TOTAL]
	if _plates_hint:
		for c in _plates_hint.get_children():
			_plates_hint.remove_child(c)
			c.queue_free()
		# key_text swaps in whatever the camera is bound to on this device
		var cam_key := GameState.key_text("[V]").trim_prefix("[").trim_suffix("]")
		_plates_hint.add_child(MenuStyle.hint_row([[cam_key, "Fire the flash"]]))
	if _plates_vbox:
		for c in _plates_vbox.get_children():
			c.queue_free()
		if plates.is_empty():
			var p_empty := Label.new()
			p_empty.text = "No plates exposed yet.\n\nPhotograph wrecks, specimens, reliefs, gates, beacons and the things that hunt you. The flash also stuns predators."
			p_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			MenuStyle.style_label(p_empty, "body", MenuStyle.COL_VELLUM_DIM)
			_plates_vbox.add_child(p_empty)
		else:
			for i in range(plates.size() - 1, -1, -1):
				var pd: Dictionary = plates[i]
				var pcard := PanelContainer.new()
				pcard.add_theme_stylebox_override("panel", _inner_card(Color(MenuStyle.COL_VELLUM, 0.35)))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", MenuStyle.PAD - 4)
				pcard.add_child(row)

				var art := PhotoPlateArt.new()
				art.custom_minimum_size = Vector2(148, 92)
				art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				art.motif = String(pd.get("motif", "mural"))
				art.plate_id = String(pd.get("id", ""))
				row.add_child(art)

				var meta_vb := VBoxContainer.new()
				meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				meta_vb.add_theme_constant_override("separation", 4)
				row.add_child(meta_vb)

				var pt := Label.new()
				pt.text = String(pd.get("title", "EXPOSED PLATE"))
				pt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				MenuStyle.style_label(pt, "caption", MenuStyle.COL_BRASS_HI)
				meta_vb.add_child(pt)

				var pc := Label.new()
				pc.text = String(pd.get("caption", ""))
				pc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				MenuStyle.style_label(pc, "body", MenuStyle.COL_VELLUM)
				meta_vb.add_child(pc)

				_plates_vbox.add_child(pcard)

	var best_txt := "%ds" % int(arch["best_sec"]) if int(arch["best_sec"]) > 0 else "—"
	_archive_label.text = "ARCHIVE      Endings %d / %d   ·   Plates %d / %d   ·   Cleared %d   ·   Severed %d   ·   Best %s" % [
		(arch["endings"] as Array).size(), GameState.ENDINGS_TOTAL, plates.size(), GameState.PLATES_TOTAL, int(arch["cleared"]), int(arch["kills"]), best_txt
	]


func _refresh_scholar() -> void:
	if _scholar_vbox == null:
		return
	for c in _scholar_vbox.get_children():
		c.queue_free()

	var rpg = GameState.ScholarRPGScript
	var hdr := Label.new()
	hdr.text = "MISKATONIC SCHOLAR SHEET   ·   RESEARCH XP: %d (TOTAL %d)   ·   CHECKS PASSED: %d" % [
		GameState.research_xp, GameState.research_xp_total, GameState.skill_checks_passed
	]
	MenuStyle.style_label(hdr, "caption", MenuStyle.COL_BRASS_HI)
	_scholar_vbox.add_child(hdr)
	_scholar_vbox.add_child(MenuStyle.divider())

	# 0. 1931 Academic Specialization (selectable in Campus Hub, badge in field)
	var bg_col := VBoxContainer.new()
	bg_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg_col.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	var bg_lbl := Label.new()
	var cur_bg: Dictionary = rpg.BACKGROUNDS.get(GameState.scholar_background, rpg.BACKGROUNDS["field_geologist"])
	bg_lbl.text = "SPECIALIZATION: %s — %s" % [String(cur_bg["name"]), String(cur_bg["summary"])]
	bg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_label(bg_lbl, "caption", MenuStyle.COL_VELLUM)
	bg_col.add_child(bg_lbl)
	if GameState.chapter == 0:
		var bg_btns := HBoxContainer.new()
		bg_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bg_btns.add_theme_constant_override("separation", MenuStyle.GAP_SM)
		for bg_id in rpg.BACKGROUND_ORDER:
			var binfo: Dictionary = rpg.BACKGROUNDS[bg_id]
			var bbtn := Button.new()
			var is_cur: bool = (GameState.scholar_background == bg_id and GameState._applied_background_id == bg_id)
			bbtn.text = ("✓ " if is_cur else "") + String(binfo["name"])
			bbtn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
			bbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bbtn.disabled = is_cur
			if is_cur:
				MenuStyle.style_button_subtle(bbtn)
			else:
				MenuStyle.style_button(bbtn)
			var cap_bg: String = String(bg_id)
			bbtn.pressed.connect(func():
				if GameState.set_scholar_background(cap_bg, true):
					AudioEngine.play_sfx("brass")
					_refresh_journal_content()
			)
			bg_btns.add_child(bbtn)
		bg_col.add_child(bg_btns)
	_scholar_vbox.add_child(bg_col)
	_scholar_vbox.add_child(MenuStyle.divider())

	# 1. Five Miskatonic Scholar Skills
	for sk in rpg.SKILL_ORDER:
		var info: Dictionary = rpg.SKILLS[sk]
		var rank := GameState.get_skill_rank(sk)
		var cost: int = rpg.upgrade_cost(rank)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", MenuStyle.GAP)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title_l := Label.new()
		title_l.text = "%s   [RANK %d / %d]   ·   %s" % [String(info["name"]), rank, rpg.RANK_MAX, String(info["dept"])]
		MenuStyle.style_label(title_l, "body", MenuStyle.COL_BRASS_HI)
		col.add_child(title_l)
		var desc_l := Label.new()
		desc_l.text = String(info["summary"])
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(desc_l, "caption", MenuStyle.COL_VELLUM_DIM)
		col.add_child(desc_l)
		row.add_child(col)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(148, 30)
		btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
		if cost < 0:
			btn.text = "MAX RANK"
			btn.disabled = true
			MenuStyle.style_button_subtle(btn)
		else:
			btn.text = "RAISE (%d XP)" % cost
			btn.disabled = GameState.research_xp < cost
			MenuStyle.style_button(btn, false, not btn.disabled)
			var captured_sk: String = sk
			btn.pressed.connect(func():
				if GameState.upgrade_scholar_skill(captured_sk):
					AudioEngine.play_sfx("brass")
					_refresh_journal_content()
			)
		row.add_child(btn)
		_scholar_vbox.add_child(row)

	_scholar_vbox.add_child(MenuStyle.divider())

	# 2. Four 3-Tier Expedition Gear Upgrades
	var ghdr := Label.new()
	ghdr.text = "EXPEDITION FIELD GEAR UPGRADES (3 TIERS)"
	MenuStyle.style_label(ghdr, "caption", MenuStyle.COL_BRASS_HI)
	_scholar_vbox.add_child(ghdr)

	for gk in rpg.GEAR_UPGRADES.keys():
		var ginfo: Dictionary = rpg.GEAR_UPGRADES[gk]
		var tier := GameState.get_gear_tier(gk)
		var gcost: int = rpg.gear_upgrade_cost(tier)
		var grow := HBoxContainer.new()
		grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grow.add_theme_constant_override("separation", MenuStyle.GAP)
		var gcol := VBoxContainer.new()
		gcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var gl := Label.new()
		gl.text = "%s   [TIER %d / %d]" % [String(ginfo["name"]), tier, rpg.GEAR_TIER_MAX]
		MenuStyle.style_label(gl, "body", MenuStyle.COL_VELLUM)
		gcol.add_child(gl)
		var gd := Label.new()
		gd.text = String(ginfo["desc"])
		gd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(gd, "caption", MenuStyle.COL_VELLUM_DIM)
		gcol.add_child(gd)
		grow.add_child(gcol)

		var gbtn := Button.new()
		gbtn.custom_minimum_size = Vector2(148, 30)
		gbtn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
		if gcost < 0:
			gbtn.text = "TIER III MAX"
			gbtn.disabled = true
			MenuStyle.style_button_subtle(gbtn)
		else:
			gbtn.text = "UPGRADE (%d XP)" % gcost
			gbtn.disabled = GameState.research_xp < gcost
			MenuStyle.style_button(gbtn, false, not gbtn.disabled)
			var captured_gk: String = String(gk)
			gbtn.pressed.connect(func():
				if GameState.upgrade_gear_tier(captured_gk):
					AudioEngine.play_sfx("workbench_craft")
					_refresh_journal_content()
			)
		grow.add_child(gbtn)
		_scholar_vbox.add_child(grow)

	_scholar_vbox.add_child(MenuStyle.divider())

	# 3. Six Faculty Side Commissions
	var chdr := Label.new()
	chdr.text = "FACULTY SIDE COMMISSIONS (%d / %d COMPLETED)" % [GameState.commissions_completed.size(), rpg.FACULTY_COMMISSIONS.size()]
	MenuStyle.style_label(chdr, "caption", MenuStyle.COL_BRASS_HI)
	_scholar_vbox.add_child(chdr)

	for cid in rpg.FACULTY_COMMISSIONS.keys():
		var comm: Dictionary = rpg.FACULTY_COMMISSIONS[cid]
		var done := GameState.commissions_completed.has(cid)
		var ready := GameState.is_commission_ready(cid)
		var crow := HBoxContainer.new()
		crow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crow.add_theme_constant_override("separation", MenuStyle.GAP)
		var ccol := VBoxContainer.new()
		ccol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cl := Label.new()
		var status_s := "COMPLETED" if done else ("READY TO TURN IN" if ready else "ACTIVE · CH. %d" % int(comm["chapter"]))
		cl.text = "%s   (%s · +%d XP)   [%s]" % [String(comm["title"]), String(comm["patron"]).capitalize(), int(comm["xp_reward"]), status_s]
		MenuStyle.style_label(cl, "body", MenuStyle.COL_VERDIGRIS if done else (MenuStyle.COL_BRASS_HI if ready else MenuStyle.COL_VELLUM))
		ccol.add_child(cl)
		var cd := Label.new()
		cd.text = String(comm["completion_reply"]) if done else String(comm["objective_hint"])
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(cd, "caption", MenuStyle.COL_VELLUM_DIM)
		ccol.add_child(cd)
		crow.add_child(ccol)
		if ready and not done:
			var cbtn := Button.new()
			cbtn.custom_minimum_size = Vector2(148, 30)
			cbtn.text = "CLAIM +%d XP" % int(comm["xp_reward"])
			cbtn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
			MenuStyle.style_button(cbtn, false, true)
			var captured_cid: String = String(cid)
			cbtn.pressed.connect(func():
				GameState.complete_commission(captured_cid)
				AudioEngine.play_sfx("brass")
				_refresh_journal_content()
			)
			crow.add_child(cbtn)
		_scholar_vbox.add_child(crow)

	_scholar_vbox.add_child(MenuStyle.divider())

	# 4. Miskatonic Department Reputation & Faction Perks
	var dhdr := Label.new()
	dhdr.text = "MISKATONIC DEPARTMENT STANDING (FACTIONS & PERKS)"
	MenuStyle.style_label(dhdr, "caption", MenuStyle.COL_BRASS_HI)
	_scholar_vbox.add_child(dhdr)

	for dk in rpg.DEPARTMENTS.keys():
		var dinfo: Dictionary = rpg.DEPARTMENTS[dk]
		var rep := GameState.get_dept_reputation(dk)
		var drk := GameState.get_dept_rank(dk)
		var title_s := "Visiting Scholar" if drk == 0 else (String(dinfo["rank1_title"]) if drk == 1 else String(dinfo["rank2_title"]))
		var dcol := VBoxContainer.new()
		dcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dl := Label.new()
		dl.text = "%s   ·   %s (%d REP · RANK %d/2)" % [String(dinfo["name"]), title_s, rep, drk]
		MenuStyle.style_label(dl, "body", MenuStyle.COL_VERDIGRIS if drk >= 2 else (MenuStyle.COL_BRASS_HI if drk == 1 else MenuStyle.COL_VELLUM))
		dcol.add_child(dl)
		var dp := Label.new()
		var p1 := "[UNLOCKED] " if drk >= 1 else "[25 REP] "
		var p2 := "[UNLOCKED] " if drk >= 2 else "[60 REP] "
		dp.text = "%s%s   |   %s%s" % [p1, String(dinfo["rank1_perk"]), p2, String(dinfo["rank2_perk"])]
		dp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(dp, "caption", MenuStyle.COL_VELLUM_DIM)
		dcol.add_child(dp)
		_scholar_vbox.add_child(dcol)

	_scholar_vbox.add_child(MenuStyle.divider())

	# 5. Orne Library Tome Training (spend 1 Campus Period in Ch. 0 for +20 XP & +12 Dept Standing)
	var thdr := Label.new()
	thdr.text = "ORNE LIBRARY STUDY TOMES (%d / %d STUDIED · 1 CAMPUS PERIOD EACH)" % [GameState.tomes_studied.size(), rpg.LIBRARY_TOMES.size()]
	MenuStyle.style_label(thdr, "caption", MenuStyle.COL_BRASS_HI)
	_scholar_vbox.add_child(thdr)

	for tid in rpg.LIBRARY_TOMES.keys():
		var tome: Dictionary = rpg.LIBRARY_TOMES[tid]
		var studied := GameState.tomes_studied.has(tid)
		var trow := HBoxContainer.new()
		trow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trow.add_theme_constant_override("separation", MenuStyle.GAP)
		var tcol := VBoxContainer.new()
		tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tl := Label.new()
		tl.text = "%s   [%s]" % [String(tome["title"]), "STUDIED" if studied else "+%d XP · +%d REP" % [int(tome["xp_gain"]), int(tome["rep_gain"])]]
		MenuStyle.style_label(tl, "body", MenuStyle.COL_VERDIGRIS if studied else MenuStyle.COL_VELLUM)
		tcol.add_child(tl)
		var tn := Label.new()
		tn.text = String(tome["note"])
		tn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(tn, "caption", MenuStyle.COL_VELLUM_DIM)
		tcol.add_child(tn)
		trow.add_child(tcol)
		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(148, 30)
		tbtn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
		if studied:
			tbtn.text = "STUDIED"
			tbtn.disabled = true
			MenuStyle.style_button_subtle(tbtn)
		elif GameState.chapter != 0:
			tbtn.text = "CAMPUS ONLY"
			tbtn.disabled = true
			MenuStyle.style_button_subtle(tbtn)
		else:
			tbtn.text = "STUDY (1 PERIOD)"
			MenuStyle.style_button(tbtn, false, true)
			var cap_tid: String = String(tid)
			tbtn.pressed.connect(func():
				var sres := GameState.study_library_tome(cap_tid)
				if bool(sres.get("ok", false)):
					AudioEngine.play_sfx("page_turn")
					_refresh_journal_content()
			)
		trow.add_child(tbtn)
		_scholar_vbox.add_child(trow)

	_scholar_vbox.add_child(MenuStyle.divider())

	# 6. Expedition Field Companion Support (Armitage / Pabodie / Wilmarth)
	var fhdr := Label.new()
	var active_comp_s := "SOLO FIELDWORK" if GameState.equipped_companion == "none" else String(rpg.COMPANIONS[GameState.equipped_companion]["name"])
	fhdr.text = "EXPEDITION FIELD COMPANION SUPPORT   ·   ACTIVE: %s" % active_comp_s
	MenuStyle.style_label(fhdr, "caption", MenuStyle.COL_BRASS_HI)
	_scholar_vbox.add_child(fhdr)

	for cid in rpg.COMPANIONS.keys():
		var comp: Dictionary = rpg.COMPANIONS[cid]
		var is_active := GameState.equipped_companion == String(cid)
		var frow := HBoxContainer.new()
		frow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frow.add_theme_constant_override("separation", MenuStyle.GAP)
		var fcol := VBoxContainer.new()
		fcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fl := Label.new()
		fl.text = "%s   ·   %s%s" % [String(comp["name"]), String(comp["role"]), "   [ASSIGNED]" if is_active else ""]
		MenuStyle.style_label(fl, "body", MenuStyle.COL_VERDIGRIS if is_active else MenuStyle.COL_VELLUM)
		fcol.add_child(fl)
		var fd := Label.new()
		fd.text = "%s  %s" % [String(comp["passive"]), String(comp["rescue"])]
		fd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		MenuStyle.style_label(fd, "caption", MenuStyle.COL_VELLUM_DIM)
		fcol.add_child(fd)
		frow.add_child(fcol)
		var fbtn := Button.new()
		fbtn.custom_minimum_size = Vector2(148, 30)
		fbtn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
		if is_active:
			fbtn.text = "UNASSIGN"
			MenuStyle.style_button_subtle(fbtn)
			fbtn.pressed.connect(func():
				GameState.set_equipped_companion("none")
				_refresh_journal_content()
			)
		else:
			fbtn.text = "ASSIGN"
			MenuStyle.style_button(fbtn, false, true)
			var cap_comp: String = String(cid)
			fbtn.pressed.connect(func():
				GameState.set_equipped_companion(cap_comp)
				AudioEngine.play_sfx("brass")
				_refresh_journal_content()
			)
		frow.add_child(fbtn)
		_scholar_vbox.add_child(frow)



