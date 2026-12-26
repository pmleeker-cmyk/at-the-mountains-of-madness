class_name ChapterCard
extends RefCounted
## The full-screen card shown when a chapter begins.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

var ui: ModalsUI
var _chapter_card: ColorRect
var _chap_eyebrow: Label
var _chap_title: Label
var _chap_sub: Label
var _chap_triptych: MignolaTriptychPanel


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_chapter_card() -> void:
	_chapter_card = ColorRect.new()
	_chapter_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chapter_card.color = Color(0.02, 0.06, 0.08, 0.94)
	_chapter_card.visible = false
	ui.add_child(_chapter_card)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chapter_card.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	_chap_eyebrow = Label.new()
	_chap_eyebrow.text = "CHAPTER II"
	_chap_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_eyebrow.add_theme_font_size_override("font_size", 13)
	_chap_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
	vb.add_child(_chap_eyebrow)

	_chap_title = Label.new()
	_chap_title.text = "THE SUBTERRANEAN SEA"
	_chap_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_title.add_theme_font_size_override("font_size", 36)
	_chap_title.add_theme_color_override("font_color", Color(0.92, 0.97, 0.98))
	vb.add_child(_chap_title)

	_chap_triptych = MignolaTriptychPanel.new()
	_chap_triptych.custom_minimum_size = Vector2(576, 152)
	_chap_triptych.set_story("chapter_2")
	vb.add_child(_chap_triptych)

	_chap_sub = Label.new()
	_chap_sub.text = "A warm phosphorescent ocean beneath four miles of ancient basalt."
	_chap_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_sub.add_theme_font_size_override("font_size", 14)
	_chap_sub.add_theme_color_override("font_color", Color(0.80, 0.90, 0.92, 0.88))
	vb.add_child(_chap_sub)


func show_chapter_card() -> void:
	if not _chapter_card:
		return
	if GameState.chapter == 0:
		_chapter_card.color = Color(0.05, 0.04, 0.032, 0.94)
		_chap_eyebrow.text = "MISKATONIC UNIVERSITY · ARKHAM, OCTOBER 1931"
		_chap_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		_chap_title.text = "THE PROFESSOR'S STUDY"
		_chap_title.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		_chap_sub.text = "History Hall — review your casebook, check your curios, and step out the study door when ready."
		_chap_sub.add_theme_color_override("font_color", Color(0.90, 0.85, 0.76, 0.90))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_4")
	elif GameState.chapter == 4:
		_chapter_card.color = Color(0.05, 0.04, 0.035, 0.95)
		_chap_eyebrow.text = "CHAPTER IV · ARKHAM, AUTUMN 1931"
		_chap_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		_chap_title.text = "MISKATONIC UNIVERSITY"
		_chap_title.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		_chap_sub.text = "A storm blackout strikes campus as the Antarctic crates awaken across Geology Hall, Orne Library, and the Catacombs."
		_chap_sub.add_theme_color_override("font_color", Color(0.90, 0.85, 0.76, 0.90))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_4")
	elif GameState.chapter == 3:
		_chapter_card.color = Color(0.03, 0.02, 0.06, 0.95)
		_chap_eyebrow.text = "CHAPTER III · BEYOND THE WESTERN MIRAGE"
		_chap_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_VIOLET)
		_chap_title.text = "THE VIOLET RIM"
		_chap_title.add_theme_color_override("font_color", Color(0.95, 0.92, 0.99))
		_chap_sub.text = "Shattered cyclopean sky-bridges facing a colossal black mountain range veiled in violet lightning."
		_chap_sub.add_theme_color_override("font_color", Color(0.86, 0.80, 0.94, 0.90))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_3")
	elif GameState.chapter == 2:
		_chapter_card.color = Color(0.02, 0.06, 0.08, 0.94)
		_chap_eyebrow.text = "CHAPTER II · BENEATH THE FIVE-POINTED VALVE"
		_chap_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_CYAN)
		_chap_title.text = "THE SUBTERRANEAN SEA"
		_chap_title.add_theme_color_override("font_color", Color(0.92, 0.97, 0.98))
		_chap_sub.text = "A warm phosphorescent ocean beneath four miles of ancient basalt."
		_chap_sub.add_theme_color_override("font_color", Color(0.80, 0.90, 0.92, 0.88))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_2")
	else:
		_chapter_card.color = Color(0.02, 0.03, 0.04, 0.94)
		_chap_eyebrow.text = "CHAPTER I · MISKATONIC EXPEDITION"
		_chap_eyebrow.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		_chap_title.text = "THE NAMELESS CITADEL"
		_chap_title.add_theme_color_override("font_color", MenuStyle.COL_SNOW)
		_chap_sub.text = "Fifty million years of frozen five-pointed masonry above Lake's silenced camp."
		_chap_sub.add_theme_color_override("font_color", Color(0.86, 0.83, 0.76, 0.88))
		if _chap_triptych:
			_chap_triptych.set_story("chapter_1")
	_chapter_card.visible = true


func hide_chapter_card() -> void:
	if _chapter_card:
		_chapter_card.visible = false


func is_visible() -> bool:
	return _chapter_card != null and _chapter_card.visible


func get_chapter_triptych_story() -> String:
	return _chap_triptych.story_key if _chap_triptych else ""
