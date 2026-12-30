class_name TitleScreen
extends RefCounted
## The title screen: History Professor framing, term options, resume and begin.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _title_overlay: ColorRect
var _title_frame: MarginContainer
var _title_vbox: VBoxContainer
var _title_actions: VBoxContainer
var _title_sub: Label
var _title_heading: Label
var _title_breath: Control
var _rpg_slot_btns: Array[Button] = []
var _rpg_continue_btn: Button
var _rpg_resume_note: Label
var _rpg_start_btn: Button
var active_rpg_slot: int = 1
var _start_btn: Button
var _btn_std: Button
var _btn_hard: Button
var _btn_resume: Button
var _resume_note: Label
var _mutator_btns: Dictionary = {}
var _mutator_hint_lbl: Label
var _options_btn: Button
var _options_box: VBoxContainer
var _options_panel: PanelContainer
var _btn_miskatonic: Button
var _btn_quit: Button
var _hint_holder: MarginContainer
var _confirm_panel: PanelContainer
var _confirm_head: Label
var _confirm_body: Label
var _confirm_proceed_btn: Button
var _confirm_cancel_btn: Button
var _pending_new_action: String = ""
var _slot_btns: Array[Button] = []
var _tutorial_row: HBoxContainer
var _btn_tut_guided: Button
var _btn_tut_skip: Button

## Width of the title column on the left of the screen.
const COLUMN_W := 400.0
## Gap between the screen edge and the title column.
const EDGE := 72
const SLOT_ROMAN: Array[String] = ["I", "II", "III"]


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_title() -> void:
	# A faint all-over tint, so the Study stays visible behind the title.
	_title_overlay = ColorRect.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.color = Color(MenuStyle.COL_INK, 0.16)
	ui.add_child(_title_overlay)

	# A soft shadow that is dark on the left (under the text) and clear on the right.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.34, 0.62, 1.0])
	grad.colors = PackedColorArray([
		Color(MenuStyle.COL_INK, 0.94), Color(MenuStyle.COL_INK, 0.74),
		Color(MenuStyle.COL_INK, 0.0), Color(MenuStyle.COL_INK, 0.0)])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.width = 256
	grad_tex.height = 4
	var scrim := TextureRect.new()
	scrim.texture = grad_tex
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(scrim)

	_title_frame = MarginContainer.new()
	_title_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_frame.add_theme_constant_override("margin_left", EDGE)
	_title_frame.add_theme_constant_override("margin_right", EDGE)
	_title_frame.add_theme_constant_override("margin_top", 56)
	_title_frame.add_theme_constant_override("margin_bottom", 60)
	_title_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(_title_frame)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuStyle.PAD + 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_frame.add_child(row)

	# --- Left column: title block, then the action group ---
	_title_vbox = VBoxContainer.new()
	_title_vbox.custom_minimum_size = Vector2(COLUMN_W, 0)
	_title_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_vbox.add_theme_constant_override("separation", MenuStyle.GAP)
	_title_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_title_vbox)
	var vbox := _title_vbox

	var eye := Label.new()
	eye.text = "MISKATONIC UNIVERSITY · ARKHAM · OCTOBER 1931"
	MenuStyle.style_label(eye, "caption", MenuStyle.COL_BRASS_HI)
	vbox.add_child(eye)

	_title_heading = Label.new()
	_title_heading.text = "NOTES FROM\nTHE NORTHWING"
	MenuStyle.style_label(_title_heading, "display", MenuStyle.COL_VELLUM)
	_title_heading.add_theme_constant_override("line_spacing", -4)
	vbox.add_child(_title_heading)

	var rule := MenuStyle.divider(MenuStyle.COL_BRASS)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.custom_minimum_size = Vector2(96, 1)
	vbox.add_child(rule)

	_title_sub = Label.new()
	_title_sub.text = "Arkham, October 1931. A professor of geology, a locked drawer, and a report he must confirm by Wednesday."
	_title_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_sub.custom_minimum_size = Vector2(COLUMN_W, 0)
	MenuStyle.style_label(_title_sub, "body", MenuStyle.COL_VELLUM_DIM)
	vbox.add_child(_title_sub)

	_title_breath = Control.new()
	_title_breath.custom_minimum_size = Vector2(0, MenuStyle.GAP_SM)
	vbox.add_child(_title_breath)

	_title_actions = VBoxContainer.new()
	_title_actions.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	_title_actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_title_actions.custom_minimum_size = Vector2(316, 0)
	vbox.add_child(_title_actions)
	var actions := _title_actions

	# --- Detective RPG Case (Primary Experience) ---
	var rpg_slot_row := HBoxContainer.new()
	rpg_slot_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	actions.add_child(rpg_slot_row)
	_rpg_slot_btns.clear()
	for r_idx in range(1, RpgState.RPG_SLOT_COUNT + 1):
		var rsb := Button.new()
		rsb.name = "TitleRpgSlotBtn_%d" % r_idx
		rsb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rsb.add_theme_font_size_override("font_size", MenuStyle.FS_MICRO)
		rsb.clip_text = false
		var cap_rslot: int = r_idx
		rsb.pressed.connect(func():
			AudioEngine.play_sfx("paper", -6.0)
			if _confirm_panel:
				_confirm_panel.visible = false
				_pending_new_action = ""
			active_rpg_slot = cap_rslot
			sync_title_controls()
		)
		rpg_slot_row.add_child(rsb)
		_rpg_slot_btns.append(rsb)

	_rpg_continue_btn = Button.new()
	_rpg_continue_btn.name = "TitleRpgContinueBtn"
	_rpg_continue_btn.text = "CONTINUE CASE"
	_rpg_continue_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rpg_continue_btn.add_theme_font_size_override("font_size", MenuStyle.FS_BODY + 2)
	MenuStyle.style_button_primary(_rpg_continue_btn)
	_rpg_continue_btn.visible = false
	_rpg_continue_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if ui._main_game():
			ui._main_game().continue_rpg_case(active_rpg_slot)
	)
	actions.add_child(_rpg_continue_btn)

	_rpg_resume_note = Label.new()
	MenuStyle.style_label(_rpg_resume_note, "caption", MenuStyle.COL_VELLUM_DIM)
	_rpg_resume_note.visible = false
	actions.add_child(_rpg_resume_note)

	_rpg_start_btn = Button.new()
	_rpg_start_btn.name = "TitleRpgStartBtn"
	_rpg_start_btn.text = "BEGIN CASE ONE"
	_rpg_start_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rpg_start_btn.add_theme_font_size_override("font_size", MenuStyle.FS_BODY + 2)
	MenuStyle.style_button_primary(_rpg_start_btn)
	_rpg_start_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		_request_new_action("rpg_case")
	)
	actions.add_child(_rpg_start_btn)

	actions.add_child(MenuStyle.divider(Color(MenuStyle.COL_BRASS, 0.35)))

	# --- Smaller Classic Expedition controls (old side-scrolling game stays accessible) ---
	_btn_resume = Button.new()
	_btn_resume.text = "CONTINUE"
	_btn_resume.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_resume.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(_btn_resume)
	_btn_resume.visible = false
	_btn_resume.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if ui._main_game():
			ui._main_game().resume_saved_expedition()
	)
	actions.add_child(_btn_resume)

	_resume_note = Label.new()
	MenuStyle.style_label(_resume_note, "micro", MenuStyle.COL_VELLUM_DIM)
	_resume_note.visible = false
	actions.add_child(_resume_note)

	_start_btn = Button.new()
	_start_btn.name = "TitleClassicBtn"
	_start_btn.text = "CLASSIC EXPEDITION"
	_start_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(_start_btn)
	_start_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		_request_new_action("campus")
	)
	actions.add_child(_start_btn)

	# Difficulty, harder rules, classic slots and chapter jump stay folded away until asked for.
	_options_btn = Button.new()
	_options_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_options_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_subtle(_options_btn)
	_options_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if _confirm_panel:
			_confirm_panel.visible = false
			_pending_new_action = ""
		_options_box.visible = not _options_box.visible
		sync_title_controls()
	)
	actions.add_child(_options_btn)

	var settings_btn := Button.new()
	settings_btn.name = "TitleSettingsBtn"
	settings_btn.text = "SETTINGS & CONTROLS"
	settings_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	settings_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_subtle(settings_btn)
	settings_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		ui.journal.open_title_settings()
	)
	actions.add_child(settings_btn)

	_btn_quit = Button.new()
	_btn_quit.text = "QUIT TO DESKTOP"
	_btn_quit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_quit.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_subtle(_btn_quit)
	_btn_quit.pressed.connect(func(): ui.get_tree().quit())
	actions.add_child(_btn_quit)

	# --- The options card: opens beside the action group, so nothing above it moves ---
	_options_panel = PanelContainer.new()
	_options_panel.add_theme_stylebox_override("panel", MenuStyle.card_style())
	_options_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_options_panel.custom_minimum_size = Vector2(392, 0)
	_options_panel.visible = false
	row.add_child(_options_panel)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", MenuStyle.GAP_SM + 4)
	_options_box.visible = false
	_options_panel.add_child(_options_box)

	var opt_head := Label.new()
	opt_head.text = "CLASSIC EXPEDITION OPTIONS"
	MenuStyle.style_label(opt_head, "header", MenuStyle.COL_BRASS_HI)
	_options_box.add_child(opt_head)
	_options_box.add_child(MenuStyle.divider())

	_options_box.add_child(_section_label("CLASSIC JOURNEY SLOTS"))
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	_options_box.add_child(slot_row)
	_slot_btns.clear()
	for s_idx in range(1, GameState.SAVE_SLOT_COUNT + 1):
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.add_theme_font_size_override("font_size", MenuStyle.FS_MICRO)
		sb.clip_text = false
		var captured_slot: int = s_idx
		sb.pressed.connect(func():
			AudioEngine.play_sfx("paper", -6.0)
			if _confirm_panel:
				_confirm_panel.visible = false
				_pending_new_action = ""
			GameState.set_active_save_slot(captured_slot, true)
			sync_title_controls()
		)
		slot_row.add_child(sb)
		_slot_btns.append(sb)

	_tutorial_row = HBoxContainer.new()
	_tutorial_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	_options_box.add_child(_tutorial_row)

	_btn_tut_guided = Button.new()
	_btn_tut_guided.name = "TitleTutorialGuidedBtn"
	_btn_tut_guided.text = "GUIDED OPENING"
	_btn_tut_guided.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tut_guided.add_theme_font_size_override("font_size", MenuStyle.FS_MICRO)
	_btn_tut_guided.pressed.connect(func():
		AudioEngine.play_sfx("paper", -6.0)
		GameState.replay_tutorial(true)
		sync_title_controls()
	)
	_tutorial_row.add_child(_btn_tut_guided)

	_btn_tut_skip = Button.new()
	_btn_tut_skip.name = "TitleTutorialSkipBtn"
	_btn_tut_skip.text = "SKIP TUTORIAL"
	_btn_tut_skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tut_skip.add_theme_font_size_override("font_size", MenuStyle.FS_MICRO)
	_btn_tut_skip.pressed.connect(func():
		AudioEngine.play_sfx("paper", -6.0)
		GameState.skip_tutorial(true)
		sync_title_controls()
	)
	_tutorial_row.add_child(_btn_tut_skip)

	_options_box.add_child(_section_label("DIFFICULTY"))
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	_options_box.add_child(diff_row)

	_btn_std = Button.new()
	_btn_std.text = "STANDARD"
	_btn_std.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_std.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	_btn_std.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.difficulty = "standard"
		sync_title_controls()
	)
	diff_row.add_child(_btn_std)

	_btn_hard = Button.new()
	_btn_hard.text = "HARD"
	_btn_hard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_hard.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	_btn_hard.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.difficulty = "hard"
		sync_title_controls()
	)
	diff_row.add_child(_btn_hard)

	_options_box.add_child(_section_label("HARDER RULES"))
	var mut_row := HBoxContainer.new()
	mut_row.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	_options_box.add_child(mut_row)

	_mutator_btns.clear()
	for m_key in ["polar_night", "shattered_mind", "blood_echo"]:
		var m_def: Dictionary = GameState.MUTATOR_DEFS[m_key]
		var mb := Button.new()
		mb.text = String(m_def["short"])
		mb.tooltip_text = String(m_def["desc"])
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.add_theme_font_size_override("font_size", MenuStyle.FS_MICRO)
		var captured_key: String = m_key
		mb.pressed.connect(func():
			AudioEngine.play_sfx("brass")
			GameState.toggle_mutator(captured_key)
			sync_title_controls()
		)
		mut_row.add_child(mb)
		_mutator_btns[m_key] = mb

	_mutator_hint_lbl = Label.new()
	_mutator_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mutator_hint_lbl.custom_minimum_size = Vector2(340, 0)
	MenuStyle.style_label(_mutator_hint_lbl, "caption", MenuStyle.COL_VELLUM_DIM)
	_options_box.add_child(_mutator_hint_lbl)

	_options_box.add_child(_section_label("EXPEDITIONS"))
	_btn_miskatonic = Button.new()
	_btn_miskatonic.text = "JUMP TO ARKHAM BLACKOUT (CH. IV)"
	_btn_miskatonic.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(_btn_miskatonic)
	_btn_miskatonic.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		_request_new_action("miskatonic")
	)
	_options_box.add_child(_btn_miskatonic)

	# --- Overwrite confirmation card: protects an existing saved journey from accidental replacement ---
	_confirm_panel = PanelContainer.new()
	_confirm_panel.add_theme_stylebox_override("panel", MenuStyle.card_style(MenuStyle.COL_FLARE_HI))
	_confirm_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_confirm_panel.custom_minimum_size = Vector2(392, 0)
	_confirm_panel.visible = false
	row.add_child(_confirm_panel)

	var confirm_vb := VBoxContainer.new()
	confirm_vb.add_theme_constant_override("separation", MenuStyle.GAP)
	_confirm_panel.add_child(confirm_vb)

	_confirm_head = Label.new()
	_confirm_head.text = "REPLACE SAVED CASE?"
	MenuStyle.style_label(_confirm_head, "header", MenuStyle.COL_FLARE_HI)
	confirm_vb.add_child(_confirm_head)
	confirm_vb.add_child(MenuStyle.divider(MenuStyle.COL_FLARE_HI))

	_confirm_body = Label.new()
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.custom_minimum_size = Vector2(344, 0)
	MenuStyle.style_label(_confirm_body, "body", MenuStyle.COL_VELLUM)
	confirm_vb.add_child(_confirm_body)

	var confirm_btns := HBoxContainer.new()
	confirm_btns.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	confirm_vb.add_child(confirm_btns)

	_confirm_cancel_btn = Button.new()
	_confirm_cancel_btn.name = "TitleConfirmCancelBtn"
	_confirm_cancel_btn.text = "KEEP SAVE"
	_confirm_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_cancel_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_primary(_confirm_cancel_btn)
	_confirm_cancel_btn.pressed.connect(func():
		AudioEngine.play_sfx("paper", -4.0)
		close_confirm()
	)
	confirm_btns.add_child(_confirm_cancel_btn)

	_confirm_proceed_btn = Button.new()
	_confirm_proceed_btn.name = "TitleConfirmProceedBtn"
	_confirm_proceed_btn.text = "OVERWRITE & BEGIN"
	_confirm_proceed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_proceed_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button(_confirm_proceed_btn, true)
	_confirm_proceed_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		var act := _pending_new_action
		close_confirm()
		_execute_new_action(act)
	)
	confirm_btns.add_child(_confirm_proceed_btn)

	# Wire explicit keyboard/gamepad focus neighbors so Cancel is always the default
	# and moving right/left switches cleanly between Keep Save and Overwrite.
	_confirm_cancel_btn.focus_neighbor_right = _confirm_proceed_btn.get_path()
	_confirm_cancel_btn.focus_neighbor_left = _confirm_proceed_btn.get_path()
	_confirm_cancel_btn.focus_neighbor_bottom = _confirm_proceed_btn.get_path()
	_confirm_cancel_btn.focus_neighbor_top = _confirm_proceed_btn.get_path()
	_confirm_proceed_btn.focus_neighbor_left = _confirm_cancel_btn.get_path()
	_confirm_proceed_btn.focus_neighbor_right = _confirm_cancel_btn.get_path()
	_confirm_proceed_btn.focus_neighbor_top = _confirm_cancel_btn.get_path()
	_confirm_proceed_btn.focus_neighbor_bottom = _confirm_cancel_btn.get_path()

	# --- Control hints: one compact row at the foot of the screen ---
	_hint_holder = MarginContainer.new()
	_hint_holder.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_holder.add_theme_constant_override("margin_left", EDGE)
	_hint_holder.add_theme_constant_override("margin_bottom", 28)
	_hint_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(_hint_holder)


## A small brass caption that names one group of options.
func _section_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	MenuStyle.style_label(lbl, "micro", MenuStyle.COL_BRASS)
	return lbl


func _slot_roman(slot_idx: int) -> String:
	var idx := clampi(slot_idx, 1, SLOT_ROMAN.size()) - 1
	return SLOT_ROMAN[idx]


func _slot_short_tag(slot_idx: int) -> String:
	var sum := GameState.get_save_slot_summary(slot_idx)
	if not sum.is_empty():
		var ch := int(sum.get("chapter", 0))
		if ch == 0:
			return "CAMPUS"
		var romans: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
		var r: String = romans[ch] if (ch >= 1 and ch < romans.size()) else str(ch)
		return "CH. %s" % r
	if GameState.is_slot_damaged(slot_idx):
		return "DAMAGED"
	return "EMPTY"


func _request_new_action(action: String) -> void:
	if action == "rpg_case":
		var rsum := RpgState.summarize_slot(GameState._storage_dir, active_rpg_slot)
		if not rsum.is_empty():
			_pending_new_action = action
			if _options_box:
				_options_box.visible = false
			var slot_r := _slot_roman(active_rpg_slot)
			var loc_title := String(rsum.get("title", "Professor's Study"))
			if _confirm_head:
				_confirm_head.text = "REPLACE SAVED CASE?"
			if _confirm_body:
				_confirm_body.text = "Case Slot %s holds a saved case in %s.\n\nStarting a new case will erase Case Slot %s (or pick another case slot on the left)." % [slot_r, loc_title, slot_r]
			if _confirm_proceed_btn:
				_confirm_proceed_btn.text = "OVERWRITE & BEGIN"
			if _confirm_panel:
				_confirm_panel.visible = true
			sync_title_controls()
			if _confirm_cancel_btn:
				_confirm_cancel_btn.grab_focus()
			return
		_execute_new_action(action)
		return

	if GameState.has_saved_run():
		_pending_new_action = action
		if _options_box:
			_options_box.visible = false
		var sum := GameState.get_saved_run_summary()
		var loc := GameState.get_chapter_location_label(int(sum.get("chapter", 0)))
		var slot_r := _slot_roman(GameState.active_save_slot)
		if _confirm_head:
			_confirm_head.text = "REPLACE SAVED JOURNEY?"
		if _confirm_body:
			_confirm_body.text = "Slot %s holds a saved journey at %s.\n\nStarting a new term will replace Slot %s (or pick another slot above). Archived endings, plates, curios, and your scholar profile remain safe." % [slot_r, loc, slot_r]
		if _confirm_proceed_btn:
			_confirm_proceed_btn.text = "OVERWRITE & BEGIN" if action == "campus" else "OVERWRITE & JUMP TO CH. IV"
		if _confirm_panel:
			_confirm_panel.visible = true
		sync_title_controls()
		if _confirm_cancel_btn:
			_confirm_cancel_btn.grab_focus()
		return
	_execute_new_action(action)


func _execute_new_action(action: String) -> void:
	var mg := ui._main_game()
	if mg == null:
		return
	if action == "rpg_case":
		mg.start_rpg_case(active_rpg_slot)
	elif action == "miskatonic":
		mg.start_miskatonic_university(true)
	else:
		GameState.is_daily_dispatch = false
		mg.start_miskatonic_campus(true)


func is_confirm_open() -> bool:
	return _confirm_panel != null and _confirm_panel.visible


func close_confirm() -> void:
	_pending_new_action = ""
	if _confirm_panel:
		_confirm_panel.visible = false
	sync_title_controls()


func refresh_hints() -> void:
	if _hint_holder == null:
		return
	for c in _hint_holder.get_children():
		_hint_holder.remove_child(c)
		c.queue_free()
	var walk_lbl := "%s/%s/%s/%s" % [
		GameState.key_label("jump"),
		GameState.key_label("move_left"),
		RpgStudyUI._walk_down_key_label(),
		GameState.key_label("move_right"),
	]
	var pairs: Array = [
		[walk_lbl, "Walk"],
		[GameState.key_label("interact"), "Examine"],
		[GameState.key_label("toggle_journal"), "Journal"],
		["ESC", "Menu"],
	]
	if ui.focus.using_controller:
		pairs = [
			["LEFT STICK", "Walk"],
			["A", "Examine"],
			[GameState.pad_label("toggle_journal"), "Journal"],
			["START", "Menu"],
		]
	_hint_holder.add_child(MenuStyle.hint_row(pairs))


func is_options_open() -> bool:
	return _options_box != null and _options_box.visible


func close_options() -> void:
	if _options_box and _options_box.visible:
		_options_box.visible = false
		sync_title_controls()


func is_showing() -> bool:
	return _title_overlay != null and _title_overlay.visible


func focus_root() -> Control:
	return _title_overlay


func default_focus() -> Control:
	if is_confirm_open() and _confirm_cancel_btn:
		return _confirm_cancel_btn
	if _rpg_continue_btn and _rpg_continue_btn.visible:
		return _rpg_continue_btn
	if _rpg_start_btn:
		return _rpg_start_btn
	return _btn_resume if _btn_resume and _btn_resume.visible else _start_btn


func sync_title_controls() -> void:
	# Sync separate Detective RPG case save slots (save_rpg_slot_1..3.json)
	for ri in range(_rpg_slot_btns.size()):
		var rslot := ri + 1
		var rsb: Button = _rpg_slot_btns[ri]
		var rsum := RpgState.summarize_slot(GameState._storage_dir, rslot)
		var rtag := "EMPTY"
		if not rsum.is_empty():
			rtag = "STUDY" if String(rsum.get("scene_id", "")) == "S1" else String(rsum.get("scene_id", "CASE"))
		rsb.text = "CASE %s · %s" % [_slot_roman(rslot), rtag]
		_style_choice(rsb, active_rpg_slot == rslot)
	var cur_rpg_sum := RpgState.summarize_slot(GameState._storage_dir, active_rpg_slot)
	if _rpg_continue_btn and _rpg_resume_note:
		if not cur_rpg_sum.is_empty():
			var clue_n := int(cur_rpg_sum.get("clues", 0))
			var clue_txt := "%d clue%s" % [clue_n, "" if clue_n == 1 else "s"]
			_rpg_continue_btn.text = "CONTINUE CASE · %s" % String(cur_rpg_sum.get("title", "STUDY")).to_upper()
			_rpg_continue_btn.visible = true
			MenuStyle.style_button_primary(_rpg_continue_btn)
			_rpg_resume_note.text = "Case Slot %s · %s · %s" % [_slot_roman(active_rpg_slot), String(cur_rpg_sum.get("datetime", "")), clue_txt]
			_rpg_resume_note.visible = true
		else:
			_rpg_continue_btn.visible = false
			_rpg_resume_note.visible = false
	if _rpg_start_btn:
		if _rpg_continue_btn and _rpg_continue_btn.visible:
			_rpg_start_btn.text = "NEW CASE"
			MenuStyle.style_button(_rpg_start_btn)
		else:
			_rpg_start_btn.text = "BEGIN CASE ONE"
			MenuStyle.style_button_primary(_rpg_start_btn)

	for i in range(_slot_btns.size()):
		var slot_idx := i + 1
		var sb: Button = _slot_btns[i]
		var tag := _slot_short_tag(slot_idx)
		sb.text = "%s · %s" % [_slot_roman(slot_idx), tag]
		var s_sum := GameState.get_save_slot_summary(slot_idx)
		sb.tooltip_text = "Journey Slot %s: %s" % [
			_slot_roman(slot_idx),
			GameState.get_chapter_location_label(int(s_sum["chapter"])) if not s_sum.is_empty() else ("Damaged save" if tag == "DAMAGED" else "Empty"),
		]
		_style_choice(sb, GameState.active_save_slot == slot_idx)
	if _btn_std and _btn_hard:
		_style_choice(_btn_std, GameState.difficulty == "standard")
		_style_choice(_btn_hard, GameState.difficulty == "hard")
	if _btn_tut_guided and _btn_tut_skip:
		var guided_on := GameState.is_tutorial_active()
		_style_choice(_btn_tut_guided, guided_on)
		_style_choice(_btn_tut_skip, not guided_on)
	var active_descs: Array[String] = []
	for m_key in ["polar_night", "shattered_mind", "blood_echo"]:
		var active := GameState.is_mutator_active(m_key)
		var m_def: Dictionary = GameState.MUTATOR_DEFS[m_key]
		if _mutator_btns.has(m_key):
			var mb: Button = _mutator_btns[m_key]
			mb.text = ("✓ " if active else "") + String(m_def["short"])
			if active:
				MenuStyle.style_button(mb, true)
			else:
				MenuStyle.style_button_subtle(mb)
		if active:
			active_descs.append(String(m_def["desc"]))
	if _options_panel and _options_box:
		_options_panel.visible = _options_box.visible
	if _options_btn:
		var d_name := "Hard" if GameState.difficulty == "hard" else "Standard"
		var extra := ""
		var extra_n := GameState.get_active_mutator_labels().size()
		if extra_n > 0:
			extra = " · %d harder rule%s" % [extra_n, "" if extra_n == 1 else "s"]
		_options_btn.text = "TERM OPTIONS · %s%s  %s" % [d_name, extra, "◂" if _options_box.visible else "▸"]
	if _mutator_hint_lbl:
		if active_descs.is_empty():
			_mutator_hint_lbl.text = "Optional. Each rule makes the expedition harsher."
			_mutator_hint_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM_DIM)
		else:
			_mutator_hint_lbl.text = "\n".join(active_descs)
			_mutator_hint_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
	if _btn_resume:
		var sum := GameState.get_saved_run_summary()
		var slot_r := _slot_roman(GameState.active_save_slot)
		if not sum.is_empty():
			var ch := int(sum["chapter"])
			var loc_lbl := GameState.get_chapter_location_label(ch).to_upper()
			var prog := "Murals %d / 3" % int(sum["murals"])
			if ch == 0:
				prog = "Autumn term"
			elif ch == 8:
				prog = "Stregoicavar · Midnight Watch"
			elif ch == 7:
				prog = "Commoriom · Eibon's Threshold"
			elif ch == 6:
				prog = "Dunwich · Sentinel Hill"
			elif ch == 5:
				prog = "Innsmouth · Spring Tide"
			elif ch == 4:
				prog = "Wards %d / 3" % int(sum["beacons"])
			elif ch == 3:
				prog = "Pylons %d / 3" % int(sum.get("pylons", 0))
			elif ch == 2:
				prog = "Beacons %d / 3" % int(sum["beacons"])
			_btn_resume.text = "CONTINUE · %s" % loc_lbl
			_btn_resume.visible = true
			_resume_note.text = "Classic Slot %s · %s" % [slot_r, prog]
			_resume_note.add_theme_color_override("font_color", MenuStyle.COL_VELLUM_DIM)
			_resume_note.visible = true
		elif GameState.is_save_damaged():
			_btn_resume.visible = false
			_resume_note.text = "Classic Slot %s save file is damaged — start Classic Expedition to reset." % slot_r
			_resume_note.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
			_resume_note.visible = true
		else:
			_btn_resume.visible = false
			_resume_note.visible = false
	# Classic expedition remains a smaller secondary button; the Case button stays primary.
	if _start_btn:
		MenuStyle.style_button(_start_btn)
	var vp := ui.get_viewport_rect().size if ui else Vector2(1280.0, 720.0)
	if vp.x <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := clampf(GameState.ui_text_scale, 1.0, 1.5)
	var col_w := minf(vp.x * 0.48, COLUMN_W * (1.0 + (s - 1.0) * 0.42))
	if _title_overlay:
		MenuStyle.apply_text_scale(_title_overlay, s)
	var compact_150 := s >= 1.25
	if _title_heading and s > 1.0:
		_title_heading.add_theme_font_size_override("font_size", clampi(roundi(float(MenuStyle.FS_DISPLAY) * minf(s, 1.18)), MenuStyle.FS_DISPLAY, 50))
	if _hint_holder:
		_hint_holder.add_theme_constant_override("margin_bottom", 18 if compact_150 else 28)
		if s > 1.0:
			MenuStyle.apply_text_scale(_hint_holder, minf(s, 1.15))
	if _title_frame:
		_title_frame.add_theme_constant_override("margin_top", 24 if compact_150 else EDGE)
		_title_frame.add_theme_constant_override("margin_bottom", 64 if compact_150 else EDGE)
	if _title_vbox:
		_title_vbox.custom_minimum_size.x = col_w
		_title_vbox.add_theme_constant_override("separation", 6 if compact_150 else MenuStyle.GAP)
	if _title_breath:
		_title_breath.custom_minimum_size.y = 2.0 if compact_150 else float(MenuStyle.GAP)
	if _title_sub:
		_title_sub.custom_minimum_size.x = col_w
	if _title_actions:
		_title_actions.custom_minimum_size.x = minf(col_w, 300.0 * (1.0 + (s - 1.0) * 0.50))
		_title_actions.add_theme_constant_override("separation", 4 if compact_150 else MenuStyle.GAP_SM + 2)


## Shows which of a pair of choices is switched on: solid brass for the one in
## use, a quiet outline for the other.
func _style_choice(btn: Button, chosen: bool) -> void:
	if chosen:
		MenuStyle.style_button_primary(btn)
	else:
		MenuStyle.style_button_subtle(btn)


func show_title() -> void:
	if _title_overlay:
		if _confirm_panel:
			_confirm_panel.visible = false
		_pending_new_action = ""
		sync_title_controls()
		_title_overlay.visible = true


func hide_title() -> void:
	if _confirm_panel:
		_confirm_panel.visible = false
	_pending_new_action = ""
	if _title_overlay:
		_title_overlay.visible = false
