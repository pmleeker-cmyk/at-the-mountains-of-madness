class_name EndingScreen
extends RefCounted
## The dispatch shown when a run ends, laid out as a 1931 newspaper front
## page: masthead, dateline, headline, a woodcut with the story beneath it,
## and a side column holding the run ledger and the what-next buttons.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

const PAGE_WIDTH := 880.0
const SIDE_WIDTH := 280.0
const FADE_IN := 0.5

var ui: ModalsUI
var _ending_overlay: ColorRect
var _end_card: PanelContainer
var _end_card_style: StyleBoxFlat
var _end_vb: VBoxContainer
var _end_masthead: Label
var _end_gaps: Array[Control] = []
var _end_title_btn: Button
var _end_side: VBoxContainer
var _end_body_scroll: ScrollContainer
var _end_ledger_scroll: ScrollContainer
var _end_eyebrow: Label # one-line run summary; kept (hidden) for the save/test tools
var _end_dateline: Label
var _end_stamp: Label
var _end_title: Label
var _end_triptych: MignolaTriptychPanel
var _end_body: Label
var _end_ledger: VBoxContainer


var _replay_btn: Button
var _ngplus_btn: Button
var _new_btn: Button
var _miskatonic_btn: Button
var _anim: Tween


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func get_ending_triptych_story() -> String:
	return _end_triptych.story_key if _end_triptych else ""


func _build_ending() -> void:
	_ending_overlay = ColorRect.new()
	_ending_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_overlay.color = Color(0.02, 0.02, 0.02, 0.92)
	_ending_overlay.visible = false
	ui.add_child(_ending_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_overlay.add_child(center)

	_end_card = PanelContainer.new()
	_end_card.custom_minimum_size = Vector2(PAGE_WIDTH, 0)
	_end_card_style = MenuStyle.card_style(MenuStyle.COL_BRASS, Color(MenuStyle.COL_INK, 0.97))
	_end_card.add_theme_stylebox_override("panel", _end_card_style)
	center.add_child(_end_card)

	_end_vb = VBoxContainer.new()
	_end_vb.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
	_end_card.add_child(_end_vb)
	var vb := _end_vb
	_end_gaps.clear()

	# --- Masthead ---
	_end_masthead = Label.new()
	_end_masthead.text = "The Arkham Advertiser"
	_end_masthead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuStyle.style_label(_end_masthead, "display", MenuStyle.COL_VELLUM)
	_end_masthead.add_theme_font_size_override("font_size", MenuStyle.FS_TITLE_COMPACT)
	_end_masthead.add_theme_font_override("font", EditorialType.serif())
	vb.add_child(_end_masthead)

	var imprint := Label.new()
	imprint.text = "MISKATONIC ARCHIVE DISPATCH"
	imprint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EditorialType.small_caps(imprint, "micro", MenuStyle.COL_BRASS, 4)
	vb.add_child(imprint)

	# --- Dateline between two rules ---
	vb.add_child(MenuStyle.divider(MenuStyle.COL_BRASS))
	var dateline := HBoxContainer.new()
	vb.add_child(dateline)
	_end_dateline = Label.new()
	_end_dateline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	EditorialType.small_caps(_end_dateline, "micro", MenuStyle.COL_VELLUM_DIM, 2)
	dateline.add_child(_end_dateline)
	var edition := Label.new()
	edition.text = "LATE EDITION · THREE CENTS"
	edition.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	EditorialType.small_caps(edition, "micro", MenuStyle.COL_VELLUM_DIM, 2)
	dateline.add_child(edition)
	vb.add_child(MenuStyle.divider(MenuStyle.COL_BRASS))

	_end_eyebrow = Label.new()
	_end_eyebrow.visible = false
	vb.add_child(_end_eyebrow)

	# --- Verdict line and headline ---
	var g1 := _gap(4)
	_end_gaps.append(g1)
	vb.add_child(g1)
	_end_stamp = Label.new()
	_end_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EditorialType.small_caps(_end_stamp, "caption", MenuStyle.COL_BRASS_HI, 3)
	vb.add_child(_end_stamp)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(_end_title, "display", MenuStyle.COL_VELLUM)
	_end_title.add_theme_font_override("font", EditorialType.serif())
	vb.add_child(_end_title)
	var g2 := _gap(4)
	_end_gaps.append(g2)
	vb.add_child(g2)
	vb.add_child(MenuStyle.divider())
	var g3 := _gap(4)
	_end_gaps.append(g3)
	vb.add_child(g3)

	# --- Two columns: the story on the left, the ledger and buttons on the right ---
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", MenuStyle.PAD)
	vb.add_child(cols)

	var story := VBoxContainer.new()
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_theme_constant_override("separation", MenuStyle.GAP)
	cols.add_child(story)

	_end_triptych = MignolaTriptychPanel.new()
	_end_triptych.custom_minimum_size = Vector2(0, 140)
	_end_triptych.set_story("escape")
	story.add_child(_end_triptych)

	_end_body_scroll = ScrollContainer.new()
	_end_body_scroll.custom_minimum_size = Vector2(0, 172)
	_end_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_end_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	story.add_child(_end_body_scroll)

	_end_body = Label.new()
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_body.add_theme_constant_override("line_spacing", 4)
	MenuStyle.style_label(_end_body, "body", Color(MenuStyle.COL_VELLUM, 0.9))
	_end_body_scroll.add_child(_end_body)

	var col_rule := ColorRect.new()
	col_rule.color = MenuStyle.COL_BRASS_DIM
	col_rule.custom_minimum_size = Vector2(1, 0)
	col_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(col_rule)

	_end_side = VBoxContainer.new()
	_end_side.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	_end_side.add_theme_constant_override("separation", MenuStyle.GAP_SM)
	cols.add_child(_end_side)

	var ledger_head := Label.new()
	ledger_head.text = "RUN LEDGER"
	EditorialType.small_caps(ledger_head, "micro", MenuStyle.COL_BRASS, 4)
	_end_side.add_child(ledger_head)
	_end_ledger_scroll = ScrollContainer.new()
	_end_ledger_scroll.custom_minimum_size = Vector2(0, 172)
	_end_ledger_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_end_ledger_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_end_side.add_child(_end_ledger_scroll)
	_end_ledger = VBoxContainer.new()
	_end_ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_ledger.add_theme_constant_override("separation", 3)
	_end_ledger_scroll.add_child(_end_ledger)
	var side := _end_side

	var push := Control.new()
	push.custom_minimum_size = Vector2(0, MenuStyle.GAP_SM)
	_end_gaps.append(push)
	side.add_child(push)

	_miskatonic_btn = Button.new()
	_miskatonic_btn.text = "CONTINUE TO ARKHAM BLACKOUT (CH. IV)"
	_miskatonic_btn.visible = false
	_miskatonic_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if ui._main_game():
			ui._main_game().start_miskatonic_university()
	)
	side.add_child(_miskatonic_btn)

	_replay_btn = Button.new()
	_replay_btn.text = "RETURN TO MISKATONIC CAMPUS"
	_replay_btn.pressed.connect(func():
		if ui._main_game():
			ui._main_game().start_miskatonic_campus(true)
	)
	side.add_child(_replay_btn)

	_ngplus_btn = Button.new()
	_ngplus_btn.text = "1932 RETURN EXPEDITION (NG+)"
	_ngplus_btn.pressed.connect(func():
		AudioEngine.play_sfx("beacon")
		if ui._main_game():
			ui._main_game().start_miskatonic_campus(true)
		GameState.start_return_expedition_ngplus()
	)
	side.add_child(_ngplus_btn)

	_new_btn = Button.new()
	_new_btn.text = "NEW ANTARCTIC EXPEDITION"
	_new_btn.pressed.connect(func():
		if ui._main_game():
			ui._main_game().restart_expedition(true)
	)
	side.add_child(_new_btn)

	_end_title_btn = Button.new()
	_end_title_btn.name = "ReturnTitleBtn"
	_end_title_btn.text = "RETURN TO TITLE"
	_end_title_btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_subtle(_end_title_btn)
	_end_title_btn.pressed.connect(func():
		hide_ending()
		if ui._main_game():
			ui._main_game().return_to_title_screen()
	)
	side.add_child(_end_title_btn)
	_style_actions(false)


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## Exactly one button is the solid-brass main action: "Continue" when the run
## leads on to Chapter IV, otherwise "Return to Miskatonic Campus".
func _style_actions(can_continue: bool) -> void:
	for btn in [_miskatonic_btn, _replay_btn, _ngplus_btn, _new_btn]:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.remove_theme_color_override(key)
		btn.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_primary(_miskatonic_btn)
	if can_continue:
		MenuStyle.style_button(_replay_btn)
	else:
		MenuStyle.style_button_primary(_replay_btn)
	MenuStyle.style_button(_ngplus_btn)
	MenuStyle.style_button_subtle(_new_btn)


## One ledger line: a dim name on the left, its value on the right.
func _add_ledger_row(caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuStyle.GAP)
	_end_ledger.add_child(row)
	var name_lbl := Label.new()
	name_lbl.text = caption
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	MenuStyle.style_label(name_lbl, "caption", MenuStyle.COL_VELLUM_DIM)
	row.add_child(name_lbl)
	var value_lbl := Label.new()
	value_lbl.text = value
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_label(value_lbl, "caption", MenuStyle.COL_VELLUM)
	row.add_child(value_lbl)
	_end_ledger.add_child(MenuStyle.divider(Color(MenuStyle.COL_BRASS, 0.18)))


func _on_ending_triggered(kind: String, title: String, body: String) -> void:
	ui.journal.toggle_journal(false)
	ui.radio.toggle_radio(false)
	ui.rubbing.close_mural_rubbing()
	ui.star_lock.close_star_lock()
	ui.puzzle.close_puzzle()
	ui.dialog.close_log()
	ui.chapter_card.hide_chapter_card()
	var stamps := {
		"escape": ["SURVIVED", MenuStyle.COL_VERDIGRIS],
		"sea_true": ["WORLD UNSEALED", MenuStyle.COL_VERDIGRIS],
		"insight": ["BEYOND THE MIRAGE", MenuStyle.COL_VIOLET],
		"miskatonic_guardian": ["ARKHAM SECURED", MenuStyle.COL_VERDIGRIS],
		"innsmouth_escape": ["COAST GUARD RESCUE", MenuStyle.COL_VERDIGRIS],
		"innsmouth_bargain": ["Y'HA-NTHLEI PACT", MenuStyle.COL_VIOLET],
		"dunwich_banished": ["SENTINEL HILL PURGED", MenuStyle.COL_VERDIGRIS],
		"dunwich_legacy": ["WHATELEY GRIMOIRE", MenuStyle.COL_VIOLET],
		"hyperborea_threshold": ["EIBON'S SEAL HELD", MenuStyle.COL_VERDIGRIS],
		"hyperborea_sleeper": ["COMMORIOM DREAM", MenuStyle.COL_VIOLET],
		"black_stone_shattered": ["MONOLITH SHATTERED", MenuStyle.COL_VERDIGRIS],
		"black_stone_vision": ["MIDNIGHT VISION", MenuStyle.COL_VIOLET],
		"dean_of_northwing": ["UNSPOKEN SYLLABUS", MenuStyle.COL_BRASS_HI],
		"cold": ["LOST · EXPOSURE", MenuStyle.COL_FLARE_HI],
		"madness": ["LOST · PSYCHOSIS", MenuStyle.COL_FLARE_HI],
	}
	var st: Array = stamps.get(kind, ["FILED", MenuStyle.COL_BRASS_HI])
	_end_stamp.text = String(st[0])
	_end_stamp.add_theme_color_override("font_color", st[1])
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_txt := (" · " + "+".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	var trait_n := GameState.get_earned_traits().size()
	var trait_txt := (" · TRAITS %d" % trait_n) if trait_n > 0 else ""
	_end_eyebrow.text = "THE ARKHAM ADVERTISER · %s · %s%s · PLATES %d · INSIGHT %d%%%s" % [
		GameState.get_world_date_label(), d_lbl, mut_txt, GameState.photos_taken.size(), roundi(GameState.insight), trait_txt
	]
	_end_dateline.text = GameState.get_world_date_label()

	# The same facts as the summary line above, set out as a ledger.
	for row in _end_ledger.get_children():
		_end_ledger.remove_child(row)
		row.queue_free()
	_add_ledger_row("Difficulty", d_lbl)
	_add_ledger_row("Photographic plates", "%d of %d" % [GameState.photos_taken.size(), GameState.PLATES_TOTAL])
	_add_ledger_row("Insight", "%d%%" % roundi(GameState.insight))
	if not mut_lbls.is_empty():
		_add_ledger_row("Mutators", " · ".join(mut_lbls))
	if trait_n > 0:
		_add_ledger_row("Traits earned", str(trait_n))
	var dossier := GameState.get_academic_dossier()
	_add_ledger_row("Academic title", String(dossier["title"]))
	_add_ledger_row("Specialization", String(dossier["background_name"]))
	if String(dossier["companion_name"]) != "Solo Fieldwork":
		_add_ledger_row("Field companion", String(dossier["companion_name"]))
	_add_ledger_row("Scholarly record", "%d XP · %d/6 Comm." % [int(dossier["research_xp_total"]), int(dossier["commissions_done"])])
	var honors := GameState.compute_run_commendations(kind)
	if not honors.is_empty():
		_add_ledger_row("Field honors", " · ".join(honors))
	if bool(dossier.get("deans_commendation", false)):
		_add_ledger_row("Dean's commendation", "1932 Return Term %d (NG+)" % int(dossier.get("ngplus_term", 1)))
	if kind in ["cold", "madness"]:
		_add_ledger_row("Scholar profile", "XP, skills & gear endure at Miskatonic")

	_end_title.text = title
	_end_body.text = body
	if _end_triptych:
		_end_triptych.set_story(kind)
	var can_continue: bool = kind in ["escape", "sea_true", "insight"]
	if _miskatonic_btn:
		_miskatonic_btn.visible = can_continue
	if _ngplus_btn:
		var is_failure := kind in ["cold", "madness"]
		_ngplus_btn.visible = not is_failure
	_style_actions(can_continue)
	var vp := ui.get_viewport_rect().size if ui else Vector2(1280.0, 720.0)
	if vp.x <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := clampf(GameState.ui_text_scale, 1.0, 1.5)
	var compact_150 := s >= 1.25
	if _end_card:
		_end_card.custom_minimum_size.x = minf(vp.x - 48.0, 1140.0 if s >= 1.35 else (980.0 if s >= 1.15 else PAGE_WIDTH))
	if _end_side:
		_end_side.custom_minimum_size.x = clampf(SIDE_WIDTH * (1.0 + (s - 1.0) * 0.45), SIDE_WIDTH, 410.0)
	if _end_card:
		MenuStyle.apply_text_scale(_end_card, s)
	if compact_150:
		if _end_masthead:
			_end_masthead.add_theme_font_size_override("font_size", 32)
		if _end_title:
			_end_title.add_theme_font_size_override("font_size", 36)
		if _end_card_style:
			_end_card_style.content_margin_top = 12
			_end_card_style.content_margin_bottom = 12
		if _end_vb:
			_end_vb.add_theme_constant_override("separation", 4)
		if _end_side:
			_end_side.add_theme_constant_override("separation", 4)
		for gp in _end_gaps:
			gp.custom_minimum_size.y = 0.0
		if _end_triptych:
			_end_triptych.custom_minimum_size.y = 88.0
		if _end_body_scroll:
			_end_body_scroll.scroll_vertical = 0
			_end_body_scroll.custom_minimum_size.y = 210.0
		if _end_ledger_scroll:
			_end_ledger_scroll.scroll_vertical = 0
			_end_ledger_scroll.custom_minimum_size.y = 116.0 if can_continue else 148.0
		if s >= 1.35:
			for btn in [_miskatonic_btn, _replay_btn, _ngplus_btn, _new_btn, _end_title_btn]:
				if btn != null:
					btn.add_theme_font_size_override("font_size", mini(btn.get_theme_font_size("font_size"), 16))
	else:
		if _end_card_style:
			_end_card_style.content_margin_top = 20
			_end_card_style.content_margin_bottom = 20
		if _end_vb:
			_end_vb.add_theme_constant_override("separation", MenuStyle.GAP_SM + 2)
		if _end_side:
			_end_side.add_theme_constant_override("separation", MenuStyle.GAP_SM)
		for idx_g in range(_end_gaps.size()):
			_end_gaps[idx_g].custom_minimum_size.y = float(MenuStyle.GAP_SM) if idx_g == _end_gaps.size() - 1 else 4.0
		if _end_triptych:
			_end_triptych.custom_minimum_size.y = 140.0
		if _end_body_scroll:
			_end_body_scroll.scroll_vertical = 0
			_end_body_scroll.custom_minimum_size.y = 188.0
		if _end_ledger_scroll:
			_end_ledger_scroll.scroll_vertical = 0
			_end_ledger_scroll.custom_minimum_size.y = 172.0
	var was_hidden := not _ending_overlay.visible
	_ending_overlay.visible = true
	if was_hidden:
		# Counts as showing straight away; only the look fades in.
		if _anim and _anim.is_valid():
			_anim.kill()
		_ending_overlay.modulate.a = 0.0
		_anim = ui.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_anim.tween_property(_ending_overlay, "modulate:a", 1.0, FADE_IN)


func is_showing() -> bool:
	return _ending_overlay != null and _ending_overlay.visible


func focus_root() -> Control:
	return _ending_overlay


func default_focus() -> Control:
	return _miskatonic_btn if (_miskatonic_btn != null and _miskatonic_btn.visible) else _replay_btn


func hide_ending() -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	if _ending_overlay:
		_ending_overlay.visible = false
		_ending_overlay.modulate.a = 1.0
