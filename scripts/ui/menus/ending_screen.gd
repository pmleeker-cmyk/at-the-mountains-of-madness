class_name EndingScreen
extends RefCounted
## The dispatch shown when a run ends, with replay and new-seed buttons.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _ending_overlay: ColorRect
var _end_eyebrow: Label
var _end_stamp: Label
var _end_title: Label
var _end_triptych: MignolaTriptychPanel
var _end_body: Label


var _replay_btn: Button
var _miskatonic_btn: Button


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func get_ending_triptych_story() -> String:
	return _end_triptych.story_key if _end_triptych else ""


func _build_ending() -> void:
	_ending_overlay = ColorRect.new()
	_ending_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_overlay.color = Color(0.02, 0.025, 0.03, 0.90)
	_ending_overlay.visible = false
	ui.add_child(_ending_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 440)
	card.add_theme_stylebox_override("panel", MenuStyle.card_style())
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_end_eyebrow = Label.new()
	_end_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_eyebrow.add_theme_font_size_override("font_size", 11)
	_end_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	vb.add_child(_end_eyebrow)

	_end_stamp = Label.new()
	_end_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stamp.add_theme_font_size_override("font_size", 12)
	vb.add_child(_end_stamp)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 30)
	_end_title.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
	vb.add_child(_end_title)

	_end_triptych = MignolaTriptychPanel.new()
	_end_triptych.custom_minimum_size = Vector2(572, 140)
	_end_triptych.set_story("escape")
	vb.add_child(_end_triptych)

	_end_body = Label.new()
	_end_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body.add_theme_font_size_override("font_size", 13)
	_end_body.add_theme_color_override("font_color", Color(0.90, 0.87, 0.80))
	vb.add_child(_end_body)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	vb.add_child(btns)

	var replay_btn := Button.new()
	replay_btn.text = "RETURN TO MISKATONIC CAMPUS"
	MenuStyle.style_button(replay_btn)
	replay_btn.pressed.connect(func():
		if ui._main_game():
			ui._main_game().start_miskatonic_campus(true)
	)
	btns.add_child(replay_btn)
	_replay_btn = replay_btn

	var new_btn := Button.new()
	new_btn.text = "NEW ANTARCTIC EXPEDITION"
	MenuStyle.style_button(new_btn)
	new_btn.pressed.connect(func():
		if ui._main_game():
			ui._main_game().restart_expedition(true)
	)
	btns.add_child(new_btn)

	_miskatonic_btn = Button.new()
	_miskatonic_btn.text = "CONTINUE TO ARKHAM BLACKOUT (CH. IV)"
	MenuStyle.style_button(_miskatonic_btn, false, true)
	_miskatonic_btn.visible = false
	_miskatonic_btn.pressed.connect(func():
		AudioEngine.play_sfx("brass")
		if ui._main_game():
			ui._main_game().start_miskatonic_university()
	)
	vb.add_child(_miskatonic_btn)


func _on_ending_triggered(kind: String, title: String, body: String) -> void:
	ui.journal.toggle_journal(false)
	ui.radio.toggle_radio(false)
	ui.rubbing.close_mural_rubbing()
	ui.star_lock.close_star_lock()
	ui.puzzle.close_puzzle()
	ui.dialog.close_log()
	ui.chapter_card.hide_chapter_card()
	var stamps := {
		"escape": ["SURVIVED", MenuStyle.COL_CYAN],
		"sea_true": ["WORLD UNSEALED", MenuStyle.COL_CYAN],
		"insight": ["BEYOND THE MIRAGE", MenuStyle.COL_VIOLET],
		"miskatonic_guardian": ["ARKHAM SECURED", MenuStyle.COL_CYAN],
		"innsmouth_escape": ["COAST GUARD RESCUE", MenuStyle.COL_CYAN],
		"innsmouth_bargain": ["Y'HA-NTHLEI PACT", MenuStyle.COL_VIOLET],
		"dunwich_banished": ["SENTINEL HILL PURGED", MenuStyle.COL_CYAN],
		"dunwich_legacy": ["WHATELEY GRIMOIRE", MenuStyle.COL_VIOLET],
		"hyperborea_threshold": ["EIBON'S SEAL HELD", MenuStyle.COL_CYAN],
		"hyperborea_sleeper": ["COMMORIOM DREAM", MenuStyle.COL_VIOLET],
		"black_stone_shattered": ["MONOLITH SHATTERED", MenuStyle.COL_CYAN],
		"black_stone_vision": ["MIDNIGHT VISION", MenuStyle.COL_VIOLET],
		"dean_of_northwing": ["UNSPOKEN SYLLABUS", MenuStyle.COL_BRASS_HI],
		"cold": ["LOST · EXPOSURE", MenuStyle.COL_FLARE_HI],
		"madness": ["LOST · PSYCHOSIS", MenuStyle.COL_FLARE_HI],
	}
	var st: Array = stamps.get(kind, ["FILED", MenuStyle.COL_BRASS_HI])
	_end_stamp.text = "[ %s ]" % st[0]
	_end_stamp.add_theme_color_override("font_color", st[1])
	var d_lbl: String = String(GameState.get_difficulty()["label"]).to_upper()
	var mut_lbls := GameState.get_active_mutator_labels()
	var mut_txt := (" · " + "+".join(mut_lbls)) if not mut_lbls.is_empty() else ""
	var trait_n := GameState.get_earned_traits().size()
	var trait_txt := (" · TRAITS %d" % trait_n) if trait_n > 0 else ""
	_end_eyebrow.text = "THE ARKHAM ADVERTISER · %s · %s%s · PLATES %d · INSIGHT %d%%%s" % [
		GameState.get_world_date_label(), d_lbl, mut_txt, GameState.photos_taken.size(), roundi(GameState.insight), trait_txt
	]
	_end_title.text = title
	_end_body.text = body
	if _end_triptych:
		_end_triptych.set_story(kind)
	if _miskatonic_btn:
		_miskatonic_btn.visible = kind in ["escape", "sea_true", "insight"]
	_ending_overlay.visible = true


func is_showing() -> bool:
	return _ending_overlay != null and _ending_overlay.visible


func focus_root() -> Control:
	return _ending_overlay


func default_focus() -> Control:
	return _replay_btn


func hide_ending() -> void:
	if _ending_overlay:
		_ending_overlay.visible = false
