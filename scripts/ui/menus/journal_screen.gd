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
const CASEBOARD_TAB := 4
var _status_label: Label
var _seals_label: Label
var _notes_vbox: VBoxContainer
var _plates_summary_lbl: Label
var _plates_vbox: VBoxContainer
var _vol_slider: HSlider
var _vol_label: Label
var _outline_slider: HSlider
var _outline_label: Label
var _fx_shake_check: CheckBox
var _fx_roll_check: CheckBox
var _fx_chrom_check: CheckBox
var _rebind_btns: Dictionary = {}
var _rebind_status_lbl: Label
var _listening_action: String = ""
var _archive_label: Label
var _base_journal_head: String = "FIELD JOURNAL"


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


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
					_rebind_status_lbl.text = "[%s] is already used by '%s' — press a different key ([ESC] cancels)..." % [OS.get_keycode_string(kc).to_upper(), clash.to_upper()]
				ui.get_viewport().set_input_as_handled()
				return
			GameState.rebind_action_key(_listening_action, kc, true)
			AudioEngine.play_sfx("brass")
			_listening_action = ""
			_refresh_rebind_buttons()
			ui.get_viewport().set_input_as_handled()
			return
	elif event is InputEventJoypadButton and event.pressed:
		var jev := event as InputEventJoypadButton
		GameState.rebind_action_joy_button(_listening_action, jev.button_index, true)
		AudioEngine.play_sfx("brass")
		_listening_action = ""
		_refresh_rebind_buttons()
		ui.get_viewport().set_input_as_handled()
		return
	elif GameState._is_trigger_event(event) and (event as InputEventJoypadMotion).axis_value >= 0.6:
		GameState.rebind_action_joy_button(_listening_action, GameState.JOY_TRIGGER_BASE + int((event as InputEventJoypadMotion).axis), true)
		AudioEngine.play_sfx("brass")
		_listening_action = ""
		_refresh_rebind_buttons()
		ui.get_viewport().set_input_as_handled()
		return


func is_listening_for_rebind() -> bool:
	return _listening_action != "" and GameState.journal_open


func refresh_hints() -> void:
	if _journal_close_btn:
		_journal_close_btn.text = close_label()
	if GameState.journal_open:
		_refresh_journal_content()


func close_label() -> String:
	return ui.focus.hint("CLOSE [TAB]", "CLOSE [B] · TABS [LB/RB]")


func focus_root() -> Control:
	return _journal_overlay


func default_focus() -> Control:
	return _tab_container.get_tab_bar() if _tab_container else null


func step_tab(direction: int) -> void:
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
	if _rebind_status_lbl:
		if _listening_action != "":
			_rebind_status_lbl.text = "LISTENING FOR '%s' — Press any Key, Gamepad Button or Trigger ([ESC] cancels)..." % _listening_action.to_upper()
			_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		else:
			_rebind_status_lbl.text = "REBINDABLE CONTROLS — Click any binding to remap Keyboard or Gamepad:"
			_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)


func _build_journal() -> void:
	_journal_overlay = ColorRect.new()
	_journal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_overlay.color = Color(0.02, 0.025, 0.03, 0.82)
	_journal_overlay.visible = false
	ui.add_child(_journal_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_overlay.add_child(center)

	_journal_card = PanelContainer.new()
	_journal_card.custom_minimum_size = Vector2(692, 504)
	_journal_style = MenuStyle.card_style()
	_journal_card.add_theme_stylebox_override("panel", _journal_style)
	center.add_child(_journal_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_journal_card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_journal_head = Label.new()
	_journal_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_head.add_theme_font_size_override("font_size", 15)
	_journal_head.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	top.add_child(_journal_head)

	_journal_close_btn = Button.new()
	MenuStyle.style_button(_journal_close_btn)
	_journal_close_btn.pressed.connect(func(): toggle_journal(false))
	top.add_child(_journal_close_btn)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tab_container)

	# Tab 1: Status & Seals
	var status_tab := VBoxContainer.new()
	status_tab.name = "Status & Seals"
	status_tab.add_theme_constant_override("separation", 12)
	_tab_container.add_child(status_tab)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	status_tab.add_child(_status_label)

	_seals_label = Label.new()
	_seals_label.add_theme_font_size_override("font_size", 14)
	_seals_label.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	status_tab.add_child(_seals_label)

	# Tab 2: Field Notes
	var notes_scroll := ScrollContainer.new()
	notes_scroll.name = "Field Notes"
	_tab_container.add_child(notes_scroll)
	_notes_vbox = VBoxContainer.new()
	_notes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_vbox.add_theme_constant_override("separation", 8)
	notes_scroll.add_child(_notes_vbox)

	# Tab 3: Photographic Plates (1931 Folding Bellows Flash Archive)
	var plates_tab := VBoxContainer.new()
	plates_tab.name = "Photographic Plates"
	plates_tab.add_theme_constant_override("separation", 8)
	_tab_container.add_child(plates_tab)

	_plates_summary_lbl = Label.new()
	_plates_summary_lbl.add_theme_font_size_override("font_size", 12)
	_plates_summary_lbl.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	plates_tab.add_child(_plates_summary_lbl)

	var plates_scroll := ScrollContainer.new()
	plates_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plates_tab.add_child(plates_scroll)
	_plates_vbox = VBoxContainer.new()
	_plates_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plates_vbox.add_theme_constant_override("separation", 8)
	plates_scroll.add_child(_plates_vbox)

	# Tab 4: Controls & Settings (Volume, Ink Outline Weight Slider & Rebindable Controls)
	var ctrl_scroll := ScrollContainer.new()
	ctrl_scroll.name = "Controls & Settings"
	_tab_container.add_child(ctrl_scroll)

	var ctrl_tab := VBoxContainer.new()
	ctrl_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_tab.add_theme_constant_override("separation", 10)
	ctrl_scroll.add_child(ctrl_tab)

	var sliders_row := HBoxContainer.new()
	sliders_row.add_theme_constant_override("separation", 18)
	ctrl_tab.add_child(sliders_row)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	sliders_row.add_child(vol_row)
	var vl := Label.new()
	vl.text = "VOLUME:"
	vl.add_theme_font_size_override("font_size", 12)
	vol_row.add_child(vl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.value = GameState.volume * 100.0
	_vol_slider.custom_minimum_size = Vector2(130, 20)
	_vol_slider.value_changed.connect(func(v: float):
		GameState.volume = clampf(v / 100.0, 0.0, 1.0)
		GameState.save_settings()
		AudioEngine.apply_volume_settings()
		_vol_label.text = "%d%%" % roundi(v)
	)
	vol_row.add_child(_vol_slider)
	_vol_label = Label.new()
	_vol_label.custom_minimum_size = Vector2(38, 0)
	_vol_label.add_theme_font_size_override("font_size", 12)
	_vol_label.text = "%d%%" % roundi(GameState.volume * 100.0)
	vol_row.add_child(_vol_label)

	var out_row := HBoxContainer.new()
	out_row.add_theme_constant_override("separation", 8)
	sliders_row.add_child(out_row)
	var ol := Label.new()
	ol.text = "INK OUTLINE WEIGHT:"
	ol.add_theme_font_size_override("font_size", 12)
	out_row.add_child(ol)
	_outline_slider = HSlider.new()
	_outline_slider.min_value = 0.0
	_outline_slider.max_value = 150.0
	_outline_slider.step = 5.0
	_outline_slider.value = GameState.outline_scale * 100.0
	_outline_slider.custom_minimum_size = Vector2(136, 20)
	_outline_slider.value_changed.connect(func(v: float):
		GameState.set_outline_scale(v / 100.0)
		_outline_label.text = "%d%%" % roundi(v)
	)
	out_row.add_child(_outline_slider)
	_outline_label = Label.new()
	_outline_label.custom_minimum_size = Vector2(42, 0)
	_outline_label.add_theme_font_size_override("font_size", 12)
	_outline_label.text = "%d%%" % roundi(GameState.outline_scale * 100.0)
	out_row.add_child(_outline_label)

	var fx_row := HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 14)
	ctrl_tab.add_child(fx_row)

	_fx_shake_check = CheckBox.new()
	_fx_shake_check.text = "SCREEN SHAKE"
	_fx_shake_check.button_pressed = GameState.fx_screen_shake
	_fx_shake_check.add_theme_font_size_override("font_size", 11)
	_fx_shake_check.toggled.connect(func(v: bool):
		GameState.fx_screen_shake = v
		GameState.save_settings()
	)
	fx_row.add_child(_fx_shake_check)

	_fx_roll_check = CheckBox.new()
	_fx_roll_check.text = "LOCK CAMERA ROLL"
	_fx_roll_check.button_pressed = GameState.fx_camera_roll_lock
	_fx_roll_check.add_theme_font_size_override("font_size", 11)
	_fx_roll_check.toggled.connect(func(v: bool):
		GameState.fx_camera_roll_lock = v
		GameState.save_settings()
	)
	fx_row.add_child(_fx_roll_check)

	_fx_chrom_check = CheckBox.new()
	_fx_chrom_check.text = "CHROMATIC ABERRATION"
	_fx_chrom_check.button_pressed = GameState.fx_chromatic_aberration
	_fx_chrom_check.add_theme_font_size_override("font_size", 11)
	_fx_chrom_check.toggled.connect(func(v: bool):
		GameState.fx_chromatic_aberration = v
		GameState.save_settings()
	)
	fx_row.add_child(_fx_chrom_check)

	var btn_bar := HBoxContainer.new()
	btn_bar.add_theme_constant_override("separation", 8)
	ctrl_tab.add_child(btn_bar)

	var fs_btn := Button.new()
	fs_btn.text = "FULLSCREEN"
	fs_btn.add_theme_font_size_override("font_size", 11)
	MenuStyle.style_button(fs_btn)
	fs_btn.pressed.connect(func():
		var mode := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	)
	btn_bar.add_child(fs_btn)

	var reset_binds_btn := Button.new()
	reset_binds_btn.text = "RESET DEFAULT BINDS"
	reset_binds_btn.add_theme_font_size_override("font_size", 11)
	MenuStyle.style_button(reset_binds_btn)
	reset_binds_btn.pressed.connect(func():
		_listening_action = ""
		AudioEngine.play_sfx("brass")
		GameState.reset_default_keybinds()
		_refresh_rebind_buttons()
	)
	btn_bar.add_child(reset_binds_btn)

	var save_btn := Button.new()
	save_btn.text = "SAVE EXPEDITION & TITLE"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.add_theme_font_size_override("font_size", 11)
	MenuStyle.style_button(save_btn, false, true)
	save_btn.pressed.connect(func():
		if ui._main_game():
			ui._main_game().save_and_return_to_title()
	)
	btn_bar.add_child(save_btn)

	_rebind_status_lbl = Label.new()
	_rebind_status_lbl.text = "REBINDABLE CONTROLS — Click any binding to remap Keyboard or Gamepad:"
	_rebind_status_lbl.add_theme_font_size_override("font_size", 11)
	_rebind_status_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	ctrl_tab.add_child(_rebind_status_lbl)

	var bind_grid := GridContainer.new()
	bind_grid.columns = 2
	bind_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_grid.add_theme_constant_override("h_separation", 18)
	bind_grid.add_theme_constant_override("v_separation", 5)
	ctrl_tab.add_child(bind_grid)

	_rebind_btns.clear()
	for item in GameState.REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 6)

		var al := Label.new()
		al.text = String(item["label"])
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.add_theme_font_size_override("font_size", 11)
		al.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		cell.add_child(al)

		var rb := Button.new()
		rb.custom_minimum_size = Vector2(138, 26)
		rb.add_theme_font_size_override("font_size", 11)
		rb.text = GameState.get_action_binding_label(act)
		MenuStyle.style_button(rb)
		var captured_act: String = act
		rb.pressed.connect(func(): begin_rebind_action(captured_act))
		cell.add_child(rb)
		_rebind_btns[act] = rb
		bind_grid.add_child(cell)

	var stick_note := Label.new()
	stick_note.text = "Aiming: hold [F / LT] Flare or [C / RT] Charge, steer with Mouse, W/A/S/D or the Right Stick, and release to throw."
	stick_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stick_note.add_theme_font_size_override("font_size", 11)
	stick_note.add_theme_color_override("font_color", Color(0.80, 0.77, 0.70, 0.80))
	ctrl_tab.add_child(stick_note)

	# Tab 5: Caseboard (the campus investigation: leads, their steps and what has been packed)
	var case_scroll := ScrollContainer.new()
	case_scroll.name = "Caseboard"
	case_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_container.add_child(case_scroll)
	_case_vbox = VBoxContainer.new()
	_case_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_case_vbox.add_theme_constant_override("separation", 8)
	case_scroll.add_child(_case_vbox)

	_journal_whisper = Label.new()
	_journal_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_journal_whisper.add_theme_font_size_override("font_size", 11)
	_journal_whisper.add_theme_color_override("font_color", Color(0.86, 0.36, 0.32, 0.85))
	_journal_whisper.visible = false
	vb.add_child(_journal_whisper)

	_archive_label = Label.new()
	_archive_label.add_theme_font_size_override("font_size", 12)
	_archive_label.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	vb.add_child(_archive_label)


func toggle_journal(force = null) -> void:
	if not GameState.started or GameState.ended:
		return
	var next: bool = (not GameState.journal_open) if force == null else bool(force)
	if next != GameState.journal_open:
		AudioEngine.play_sfx("paper")
		if next and ui.psychosis.get_psychosis_tier() >= 2:
			AudioEngine.play_sfx("pipe_beckon", -22.0, 0.94)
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
var _caseboard_selected_pin: String = "miskatonic"
var _caseboard_depart_btn: Button = null


func get_caseboard_map_summary() -> Dictionary:
	for c in _case_vbox.get_children():
		if c.has_method("get_map_summary"):
			return c.call("get_map_summary")
	return {}


func depart_from_caseboard_pin(pin_id: String = "") -> bool:
	var target := pin_id if pin_id != "" else _caseboard_selected_pin
	var mg := ui._main_game()
	if mg == null or GameState.chapter != 0:
		return false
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
	if _caseboard_depart_btn != null and is_instance_valid(_caseboard_depart_btn):
		var labels := {
			"miskatonic": "BEGIN CAMPUS BLACKOUT (CH. IV · MISKATONIC)",
			"antarctica": "DEPART FOR ANTARCTICA (CH. I · ROSS ICE BARRIER)",
			"innsmouth": "DEPART FOR INNSMOUTH (CH. V · DEVIL'S REEF)",
			"dunwich": "DEPART FOR DUNWICH (CH. VI · SENTINEL HILL)",
			"hyperborea": "DEPART FOR COMMORIOM (CH. VII · C. A. SMITH)",
			"stregoicavar": "DEPART FOR STREGOICAVAR (CH. VIII · R. E. HOWARD)",
		}
		_caseboard_depart_btn.text = String(labels.get(pin_id, "DEPART ON EXPEDITION"))


func _refresh_caseboard() -> void:
	for c in _case_vbox.get_children():
		_case_vbox.remove_child(c)
		c.queue_free()
	_caseboard_depart_btn = null
	var board := GameState.get_campus_caseboard()
	var closed := 0
	for lead in board:
		if String(lead["status"]) == "CLOSED":
			closed += 1
	var head := Label.new()
	head.text = "INVESTIGATION NOTES · AUTUMN TERM 1931 · %d OF %d LEADS CLOSED" % [closed, board.size()]
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	_case_vbox.add_child(head)
	var map_canvas: Control = CaseboardMapCanvasScript.new()
	map_canvas.call("refresh_from_state")
	map_canvas.connect("node_selected", _on_caseboard_pin_selected)
	_case_vbox.add_child(map_canvas)
	if GameState.chapter == 0:
		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 8)
		_caseboard_depart_btn = Button.new()
		_caseboard_depart_btn.text = "BEGIN CAMPUS BLACKOUT (CH. IV · MISKATONIC)"
		MenuStyle.style_button(_caseboard_depart_btn, false, false)
		_caseboard_depart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_caseboard_depart_btn.pressed.connect(func(): depart_from_caseboard_pin(_caseboard_selected_pin))
		act_row.add_child(_caseboard_depart_btn)
		_case_vbox.add_child(act_row)
		_on_caseboard_pin_selected(_caseboard_selected_pin)
	if GameState.chapter == 0:
		var next := GameState.next_campus_lead()
		var nl := Label.new()
		nl.text = "NEXT   " + (String(next["text"]) if not next.is_empty() else "Every lead is closed. Depart from the Study door when you are ready.")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		_case_vbox.add_child(nl)

	# The parchment map: the three rooms, where you stand, and twine to where each lead points
	var case_map := CaseboardMap.new()
	_case_vbox.add_child(case_map)
	case_map.refresh()

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_case_vbox.add_child(grid)
	for lead in board:
		var status := String(lead["status"])
		var col := MenuStyle.COL_CYAN if status == "CLOSED" else (MenuStyle.COL_BRASS_HI if status == "IN HAND" else MenuStyle.COL_BRASS)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", MenuStyle.card_style(col, Color(0.06, 0.055, 0.05, 0.9)))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)
		var th := Label.new()
		th.text = "%s   [%s]" % [String(lead["title"]), status]
		th.add_theme_font_size_override("font_size", 12)
		th.add_theme_color_override("font_color", col)
		cv.add_child(th)
		var rm := Label.new()
		rm.text = String(lead["room"])
		rm.add_theme_font_size_override("font_size", 10)
		rm.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66, 0.75))
		cv.add_child(rm)
		var sm := Label.new()
		sm.text = String(lead["summary"])
		sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sm.custom_minimum_size.x = 240.0
		sm.add_theme_font_size_override("font_size", 11)
		sm.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		cv.add_child(sm)
		for st in lead["steps"]:
			var sl := Label.new()
			var done := bool(st["done"])
			sl.text = ("✓  " if done else "·   ") + String(st["text"])
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.custom_minimum_size.x = 240.0
			sl.add_theme_font_size_override("font_size", 11)
			sl.add_theme_color_override("font_color", MenuStyle.COL_CYAN if done else Color(0.78, 0.74, 0.66, 0.85))
			cv.add_child(sl)
		grid.add_child(card)

	var packed := Label.new()
	packed.text = GameState.get_campus_prep_summary()
	packed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	packed.add_theme_font_size_override("font_size", 11)
	packed.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	_case_vbox.add_child(packed)

	var has_bib := (not GameState.weird_tales_read.is_empty()) or bool(GameState.letters_received.get("circle_providence", false)) or bool(GameState.letters_received.get("circle_auburn", false)) or bool(GameState.letters_received.get("circle_cross_plains", false))
	if has_bib:
		var bib_panel := PanelContainer.new()
		bib_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bib_panel.add_theme_stylebox_override("panel", MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.055, 0.05, 0.045, 0.92)))
		var bib_lbl := Label.new()
		bib_lbl.text = WeirdTalesArchive.format_bibliography(GameState.weird_tales_read, GameState.letters_received)
		bib_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bib_lbl.add_theme_font_size_override("font_size", 11)
		bib_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		bib_panel.add_child(bib_lbl)
		_case_vbox.add_child(bib_panel)

	var atlas_panel := PanelContainer.new()
	atlas_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atlas_panel.add_theme_stylebox_override("panel", MenuStyle.card_style(MenuStyle.COL_CYAN, Color(0.05, 0.055, 0.06, 0.92)))
	var atlas_lbl := Label.new()
	atlas_lbl.text = MiskatonicCurios.format_expedition_atlas(GameState.load_archive())
	atlas_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	atlas_lbl.add_theme_font_size_override("font_size", 11)
	atlas_lbl.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	atlas_panel.add_child(atlas_lbl)
	_case_vbox.add_child(atlas_panel)


func _refresh_journal_content() -> void:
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
	_status_label.text = "GOAL          %s\n\nYOU            Heat %d%%   ·   Sanity %d%%   ·   Insight %d%%   ·   Lamp %d%%\nPACK          %s\nPROGRESS   %s   ·   Tool: %s   ·   %s" % [
		goal_text,
		roundi(GameState.heat), roundi(GameState.sanity), roundi(GameState.insight), roundi(GameState.battery),
		"   ·   ".join(pack_parts),
		obj, pick_lbl, stealth_txt.capitalize(),
	]
	if GameState.chapter == 0:
		# Campus is calm: no survival readings here, only the term's work
		var room_name := String(GameState.CAMPUS_ROOMS.get(GameState.campus_room, GameState.CAMPUS_ROOMS["study"])["name"]).capitalize()
		_status_label.text = "GOAL          %s\n\nYOU ARE IN   %s, Miskatonic University\nPROGRESS   %s\n\n%s" % [goal_text, room_name, obj, GameState.get_campus_prep_summary()]
	_status_label.text = GameState.key_text(_status_label.text)
	var rom := ["I", "II", "III"]
	var s_parts: Array[String] = []
	for i in range(3):
		var g: String = GameState.known_glyphs[i]
		s_parts.append("%s: %s" % [rom[i], g if g != "" else "???"])
	_seals_label.text = "STAR LOCK SEALS:   " + "   ·   ".join(s_parts)

	if _outline_slider and _outline_label:
		_outline_slider.set_value_no_signal(GameState.outline_scale * 100.0)
		_outline_label.text = "%d%%" % roundi(GameState.outline_scale * 100.0)
	if _fx_shake_check:
		_fx_shake_check.set_pressed_no_signal(GameState.fx_screen_shake)
	if _fx_roll_check:
		_fx_roll_check.set_pressed_no_signal(GameState.fx_camera_roll_lock)
	if _fx_chrom_check:
		_fx_chrom_check.set_pressed_no_signal(GameState.fx_chromatic_aberration)
	_refresh_rebind_buttons()

	_refresh_caseboard()

	for c in _notes_vbox.get_children():
		c.queue_free()

	# At Tier 2–3 Sanity, inject a subtle phantom entry written "in your own handwriting"
	var tier := ui.psychosis.get_psychosis_tier()
	ui.psychosis._phantom_note_present = tier >= 2
	if ui.psychosis._phantom_note_present:
		var pp := PanelContainer.new()
		pp.add_theme_stylebox_override("panel", MenuStyle.card_style(MenuStyle.COL_BLOOD_BRASS, Color(0.10, 0.04, 0.04, 0.92)))
		var pvb := VBoxContainer.new()
		pp.add_child(pvb)
		var ph := Label.new()
		ph.text = "UNCATALOGED ENTRY  [HANDWRITING MATCHES YOUR OWN]"
		ph.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
		ph.add_theme_font_size_override("font_size", 11)
		pvb.add_child(ph)
		var pb := Label.new()
		var p_idx := GameState.hash_seed(GameState.seed_code) % MenuPsychosis.PHANTOM_NOTES.size()
		pb.text = MenuPsychosis.PHANTOM_NOTES[p_idx]
		pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pb.add_theme_font_size_override("font_size", 12)
		pb.add_theme_color_override("font_color", Color(0.92, 0.78, 0.74, 0.92))
		pvb.add_child(pb)
		_notes_vbox.add_child(pp)

	if GameState.journal_notes.is_empty() and not ui.psychosis._phantom_note_present:
		var empty := Label.new()
		empty.text = "No expedition notes or mural transcriptions recorded yet."
		empty.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66, 0.65))
		_notes_vbox.add_child(empty)
	else:
		for n in GameState.journal_notes:
			var p := PanelContainer.new()
			var nkind := String(n["kind"])
			var bcol := MenuStyle.COL_CYAN if nkind == "mural" else (Color(0.84, 0.88, 0.95) if nkind == "photo" else MenuStyle.COL_BRASS)
			p.add_theme_stylebox_override("panel", MenuStyle.card_style(bcol, Color(0.06, 0.055, 0.05, 0.9)))
			var nv := VBoxContainer.new()
			p.add_child(nv)
			var nh := Label.new()
			nh.text = "%s  [%s]" % [n["title"], n["tag"]] if String(n["tag"]) != "" else String(n["title"])
			nh.add_theme_color_override("font_color", bcol)
			nh.add_theme_font_size_override("font_size", 12)
			nv.add_child(nh)
			var nb := Label.new()
			nb.text = GameState.key_text(String(n["text"]))
			nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nb.add_theme_font_size_override("font_size", 12)
			nb.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
			nv.add_child(nb)
			_notes_vbox.add_child(p)

	var arch := GameState.load_archive()
	var plates: Array = arch.get("plates", [])
	if _plates_summary_lbl:
		_plates_summary_lbl.text = "1931 SILVER-GELATIN ARCHIVE · %d / %d PLATES EXPOSED — Press [V] to fire magnesium flash & stun predators." % [plates.size(), GameState.PLATES_TOTAL]
		_plates_summary_lbl.text = GameState.key_text(_plates_summary_lbl.text)
	if _plates_vbox:
		for c in _plates_vbox.get_children():
			c.queue_free()
		if plates.is_empty():
			var p_empty := Label.new()
			p_empty.text = "No photographic plates exposed yet.\n\nPress [V] with your 1931 Folding Bellows Camera near the Ski-Plane Wreck, Thawed Specimen, Basalt Reliefs, Five-Pointed Gate, Awakened Elder Thing, Shoggoth, Predator Clash, Sea Beacons, or Violet Rim Pylons."
			p_empty.text = GameState.key_text(p_empty.text)
			p_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			p_empty.add_theme_font_size_override("font_size", 12)
			p_empty.add_theme_color_override("font_color", Color(0.78, 0.76, 0.70, 0.75))
			_plates_vbox.add_child(p_empty)
		else:
			for i in range(plates.size() - 1, -1, -1):
				var pd: Dictionary = plates[i]
				var pcard := PanelContainer.new()
				pcard.add_theme_stylebox_override("panel", MenuStyle.card_style(Color(0.74, 0.78, 0.84, 0.88), Color(0.055, 0.058, 0.066, 0.96)))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 14)
				pcard.add_child(row)

				var art := PhotoPlateArt.new()
				art.custom_minimum_size = Vector2(132, 82)
				art.motif = String(pd.get("motif", "mural"))
				art.plate_id = String(pd.get("id", ""))
				row.add_child(art)

				var meta_vb := VBoxContainer.new()
				meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				meta_vb.add_theme_constant_override("separation", 4)
				row.add_child(meta_vb)

				var pt := Label.new()
				pt.text = "%s   [1931 GELATIN PLATE]" % String(pd.get("title", "EXPOSED PLATE"))
				pt.add_theme_font_size_override("font_size", 12)
				pt.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99))
				meta_vb.add_child(pt)

				var pc := Label.new()
				pc.text = String(pd.get("caption", ""))
				pc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				pc.add_theme_font_size_override("font_size", 12)
				pc.add_theme_color_override("font_color", Color(0.84, 0.85, 0.82))
				meta_vb.add_child(pc)

				_plates_vbox.add_child(pcard)

	var best_txt := "%ds" % int(arch["best_sec"]) if int(arch["best_sec"]) > 0 else "—"
	_archive_label.text = "ARCHIVE · ENDINGS: %d / %d   ·   PLATES: %d / %d   ·   CLEARED: %d   ·   SEVERED: %d   ·   BEST: %s" % [
		(arch["endings"] as Array).size(), GameState.ENDINGS_TOTAL, plates.size(), GameState.PLATES_TOTAL, int(arch["cleared"]), int(arch["kills"]), best_txt
	]
