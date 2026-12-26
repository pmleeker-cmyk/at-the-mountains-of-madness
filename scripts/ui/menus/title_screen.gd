class_name TitleScreen
extends RefCounted
## The title screen: seed entry, daily dispatch, difficulty, mutators, resume and begin.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _title_overlay: ColorRect
var _seed_input: LineEdit
var _start_btn: Button
var _legend: Label
var _btn_daily: Button
var _btn_std: Button
var _btn_hard: Button
var _btn_resume: Button
var _mutator_btns: Dictionary = {}
var _mutator_hint_lbl: Label
var _options_btn: Button
var _options_box: VBoxContainer
var _btn_miskatonic: Button


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_title() -> void:
	_title_overlay = ColorRect.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.color = Color(0.02, 0.025, 0.03, 0.64)
	ui.add_child(_title_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(588, 0)
	vbox.add_theme_constant_override("separation", 10)
	center.add_child(vbox)

	var eye := Label.new()
	eye.text = "MISKATONIC UNIVERSITY ANTARCTIC EXPEDITION · 1931"
	eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eye.add_theme_font_size_override("font_size", 11)
	eye.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	vbox.add_child(eye)

	var title := Label.new()
	title.text = "AT THE MOUNTAINS\nOF MADNESS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Lake's party went quiet beyond the mountains. Follow them into the ruins under the ice, learn what they found, and get out warm and sane."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78, 0.92))
	vbox.add_child(sub)

	# Seed, difficulty and mutators are tucked away until asked for
	_options_btn = Button.new()
	_options_btn.add_theme_font_size_override("font_size", 11)
	MenuStyle.style_button(_options_btn)
	_options_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_options_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		_options_box.visible = not _options_box.visible
		sync_title_controls()
	)
	vbox.add_child(_options_btn)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 10)
	_options_box.visible = false
	vbox.add_child(_options_box)

	var seed_row := HBoxContainer.new()
	seed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seed_row.add_theme_constant_override("separation", 8)
	_options_box.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "WORLD SEED:"
	seed_lbl.add_theme_font_size_override("font_size", 12)
	seed_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	seed_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.custom_minimum_size = Vector2(118, 30)
	_seed_input.max_length = 12
	_seed_input.text_submitted.connect(func(txt: String):
		GameState.is_daily_dispatch = false
		GameState.build_expedition(txt, GameState.difficulty)
		if ui._main_game():
			ui._main_game().rebuild_all()
			ui._main_game().start_expedition()
	)
	seed_row.add_child(_seed_input)

	var reroll := Button.new()
	reroll.text = "ROLL SEED"
	MenuStyle.style_button(reroll)
	reroll.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.is_daily_dispatch = false
		GameState.build_expedition(GameState.random_seed_code(), GameState.difficulty)
		if ui._main_game():
			ui._main_game().rebuild_all()
	)
	seed_row.add_child(reroll)

	_btn_daily = Button.new()
	_btn_daily.text = "DAILY DISPATCH (%s)" % GameState.daily_seed_code()
	MenuStyle.style_button(_btn_daily, false, true)
	_btn_daily.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if ui._main_game():
			ui._main_game().start_daily_dispatch()
	)
	seed_row.add_child(_btn_daily)

	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 10)
	_options_box.add_child(diff_row)

	_btn_std = Button.new()
	_btn_std.text = "STANDARD"
	MenuStyle.style_button(_btn_std)
	_btn_std.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.build_expedition(_seed_input.text, "standard")
		if ui._main_game():
			ui._main_game().rebuild_all()
	)
	diff_row.add_child(_btn_std)

	_btn_hard = Button.new()
	_btn_hard.text = "POLAR GALE (HARD)"
	MenuStyle.style_button(_btn_hard, true)
	_btn_hard.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.build_expedition(_seed_input.text, "hard")
		if ui._main_game():
			ui._main_game().rebuild_all()
	)
	diff_row.add_child(_btn_hard)

	var mut_row := HBoxContainer.new()
	mut_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mut_row.add_theme_constant_override("separation", 8)
	_options_box.add_child(mut_row)

	var mut_lbl := Label.new()
	mut_lbl.text = "HARDER RULES:"
	mut_lbl.add_theme_font_size_override("font_size", 11)
	mut_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	mut_row.add_child(mut_lbl)

	_mutator_btns.clear()
	for m_key in ["polar_night", "shattered_mind", "blood_echo"]:
		var m_def: Dictionary = GameState.MUTATOR_DEFS[m_key]
		var mb := Button.new()
		mb.text = String(m_def["short"])
		mb.tooltip_text = String(m_def["desc"])
		mb.add_theme_font_size_override("font_size", 11)
		MenuStyle.style_button(mb)
		var captured_key: String = m_key
		mb.pressed.connect(func():
			AudioEngine.play_sfx("brass")
			GameState.toggle_mutator(captured_key)
			GameState.build_expedition(_seed_input.text, GameState.difficulty)
			if ui._main_game():
				ui._main_game().rebuild_all()
		)
		mut_row.add_child(mb)
		_mutator_btns[m_key] = mb

	_mutator_hint_lbl = Label.new()
	_mutator_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mutator_hint_lbl.add_theme_font_size_override("font_size", 11)
	_mutator_hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68, 0.80))
	_options_box.add_child(_mutator_hint_lbl)

	var camp_row := HBoxContainer.new()
	camp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_options_box.add_child(camp_row)

	var btn_mu := Button.new()
	btn_mu.text = "ENTER MISKATONIC UNIVERSITY (CH. IV · ARKHAM 1931)"
	MenuStyle.style_button(btn_mu, false, true)
	btn_mu.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		var typed := GameState.normalize_seed(_seed_input.text)
		if typed != GameState.seed_code:
			GameState.build_expedition(typed, GameState.difficulty)
		if ui._main_game():
			ui._main_game().start_miskatonic_university()
	)
	camp_row.add_child(btn_mu)
	_btn_miskatonic = btn_mu

	var start_wrap := HBoxContainer.new()
	start_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	start_wrap.add_theme_constant_override("separation", 12)
	vbox.add_child(start_wrap)

	_btn_resume = Button.new()
	_btn_resume.text = "  RESUME EXPEDITION  "
	_btn_resume.add_theme_font_size_override("font_size", 15)
	_btn_resume.add_theme_stylebox_override("normal", MenuStyle.btn_style(Color(0.08, 0.14, 0.16, 0.96), MenuStyle.COL_CYAN))
	_btn_resume.add_theme_stylebox_override("hover", MenuStyle.btn_style(MenuStyle.COL_CYAN, MenuStyle.COL_SNOW))
	_btn_resume.add_theme_stylebox_override("pressed", MenuStyle.btn_style(MenuStyle.COL_CYAN.darkened(0.25), MenuStyle.COL_SNOW))
	_btn_resume.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	_btn_resume.add_theme_color_override("font_hover_color", Color(0.05, 0.06, 0.07))
	_btn_resume.add_theme_stylebox_override("focus", MenuStyle.focus_style())
	_btn_resume.visible = false
	_btn_resume.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if ui._main_game():
			ui._main_game().resume_saved_expedition()
	)
	start_wrap.add_child(_btn_resume)

	var start_btn := Button.new()
	start_btn.text = "  BEGIN DESCENT  "
	start_btn.add_theme_font_size_override("font_size", 16)
	MenuStyle.style_button(start_btn)
	start_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		GameState.is_daily_dispatch = false
		var typed := GameState.normalize_seed(_seed_input.text)
		if typed != GameState.seed_code:
			GameState.build_expedition(typed, GameState.difficulty)
			if ui._main_game():
				ui._main_game().rebuild_all()
		if ui._main_game():
			ui._main_game().start_expedition()
	)
	start_wrap.add_child(start_btn)
	_start_btn = start_btn
	vbox.move_child(start_wrap, sub.get_index() + 1)

	var legend := Label.new()
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 11)
	legend.add_theme_color_override("font_color", Color(0.84, 0.80, 0.72, 0.78))
	vbox.add_child(legend)
	_legend = legend


func refresh_hints() -> void:
	if _legend:
		_legend.text = ui.focus.hint(
			"A/D: Move · W: Jump · E: Use · SPACE: Dash · TAB: Journal, with every control listed inside",
			"STICK: Move · A: Jump · X: Use · B: Dash · BACK: Journal, with every control listed inside")


func is_showing() -> bool:
	return _title_overlay != null and _title_overlay.visible


func focus_root() -> Control:
	return _title_overlay


func default_focus() -> Control:
	return _btn_resume if _btn_resume and _btn_resume.visible else _start_btn


func sync_title_controls() -> void:
	if _seed_input:
		_seed_input.text = GameState.seed_code
	if _btn_daily:
		_btn_daily.text = "DAILY DISPATCH (%s)" % GameState.daily_seed_code()
	if _btn_std and _btn_hard:
		_btn_std.modulate = Color.WHITE if GameState.difficulty == "standard" else Color(0.65, 0.65, 0.65)
		_btn_hard.modulate = Color.WHITE if GameState.difficulty == "hard" else Color(0.65, 0.65, 0.65)
	var active_descs: Array[String] = []
	for m_key in ["polar_night", "shattered_mind", "blood_echo"]:
		var active := GameState.is_mutator_active(m_key)
		var m_def: Dictionary = GameState.MUTATOR_DEFS[m_key]
		if _mutator_btns.has(m_key):
			var mb: Button = _mutator_btns[m_key]
			mb.text = ("✓ " if active else "") + String(m_def["short"])
			MenuStyle.style_button(mb, active)
			mb.modulate = Color.WHITE if active else Color(0.74, 0.72, 0.68)
		if active:
			active_descs.append(String(m_def["desc"]))
	if _options_btn:
		var d_name := "Hard" if GameState.difficulty == "hard" else "Standard"
		var extra := ""
		var extra_n := GameState.get_active_mutator_labels().size()
		if extra_n > 0:
			extra = " · %d harder rule%s" % [extra_n, "" if extra_n == 1 else "s"]
		_options_btn.text = "  %s EXPEDITION OPTIONS · Seed %s · %s%s  " % ["▲" if _options_box.visible else "▼", GameState.seed_code, d_name, extra]
	if _mutator_hint_lbl:
		if active_descs.is_empty():
			_mutator_hint_lbl.text = "Polar Night (0% daylight) · Shattered Mind (35% San) · Resonant Halls (+45% Echo)"
			_mutator_hint_lbl.add_theme_color_override("font_color", Color(0.80, 0.76, 0.68, 0.72))
		else:
			_mutator_hint_lbl.text = "ACTIVE: " + "   |   ".join(active_descs)
			_mutator_hint_lbl.add_theme_color_override("font_color", MenuStyle.COL_FLARE_HI)
	if _btn_resume:
		var sum := GameState.get_saved_run_summary()
		if not sum.is_empty():
			var ch := int(sum["chapter"])
			var ch_rom := "III" if ch == 3 else ("II" if ch == 2 else "I")
			var prog := "MURALS %d/3" % int(sum["murals"])
			if ch == 3:
				prog = "PYLONS %d/3" % int(sum.get("pylons", 0))
			elif ch == 2:
				prog = "BEACONS %d/3" % int(sum["beacons"])
			_btn_resume.text = "  RESUME %s · CH %s (%s)  " % [String(sum["seed_code"]), ch_rom, prog]
			_btn_resume.visible = true
		else:
			_btn_resume.visible = false


func show_title() -> void:
	if _title_overlay:
		sync_title_controls()
		_title_overlay.visible = true


func hide_title() -> void:
	if _title_overlay:
		_title_overlay.visible = false
