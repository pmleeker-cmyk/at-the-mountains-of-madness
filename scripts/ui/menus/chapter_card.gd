class_name ChapterCard
extends RefCounted
## The full-screen title card shown when a chapter begins: a Roman-numeral
## chapter line between brass rules, the chapter title, a three-panel woodcut,
## and a one-line epigraph.
##
## One of the menu parts owned by ModalsUI (scripts/ui/modals_ui.gd).

const FADE_IN := 0.45
const COLUMN_WIDTH := 600.0

## What each chapter's card says. "tint" is the colour of the darkness behind
## the card; "story" picks the woodcut triptych.
const CARDS := {
	0: {
		"numeral": "PROLOGUE",
		"eyebrow": "MISKATONIC UNIVERSITY · ARKHAM, OCTOBER 1931",
		"title": "THE PROFESSOR'S STUDY",
		"sub": "History Hall — review your casebook, check your curios, and step out the study door when ready.",
		"tint": Color(0.05, 0.04, 0.032, 0.94),
		"story": "chapter_4",
	},
	1: {
		"numeral": "CHAPTER I",
		"eyebrow": "MISKATONIC EXPEDITION",
		"title": "THE NAMELESS CITADEL",
		"sub": "Fifty million years of frozen five-pointed masonry above Lake's silenced camp.",
		"tint": Color(0.02, 0.03, 0.04, 0.94),
		"story": "chapter_1",
	},
	2: {
		"numeral": "CHAPTER II",
		"eyebrow": "BENEATH THE FIVE-POINTED VALVE",
		"title": "THE SUBTERRANEAN SEA",
		"sub": "A warm phosphorescent ocean beneath four miles of ancient basalt.",
		"tint": Color(0.02, 0.05, 0.065, 0.94),
		"story": "chapter_2",
	},
	3: {
		"numeral": "CHAPTER III",
		"eyebrow": "BEYOND THE WESTERN MIRAGE",
		"title": "THE VIOLET RIM",
		"sub": "Shattered cyclopean sky-bridges facing a colossal black mountain range veiled in violet lightning.",
		"tint": Color(0.035, 0.022, 0.06, 0.95),
		"story": "chapter_3",
	},
	4: {
		"numeral": "CHAPTER IV",
		"eyebrow": "ARKHAM, AUTUMN 1931",
		"title": "MISKATONIC UNIVERSITY",
		"sub": "A storm blackout strikes campus as the Antarctic crates awaken across Geology Hall, Orne Library, and the Catacombs.",
		"tint": Color(0.05, 0.04, 0.035, 0.95),
		"story": "chapter_4",
	},
	5: {
		"numeral": "CHAPTER V",
		"eyebrow": "ESSEX COUNTY COAST · OCTOBER 1931",
		"title": "THE SHADOW OVER INNSMOUTH",
		"sub": "Rotting wharves, rising spring tides, and salt-wet eyes watching every blaze of your carbide lamp.",
		"tint": Color(0.02, 0.055, 0.06, 0.95),
		"story": "chapter_5",
	},
	6: {
		"numeral": "CHAPTER VI",
		"eyebrow": "NORTH-CENTRAL MASSACHUSETTS · OCTOBER 1931",
		"title": "THE DUNWICH HORROR",
		"sub": "An unseen giant shakes the autumn hillside—coat the dust with the Powder of Ibn-Ghazi and recite Armitage's verses at Sentinel Hill.",
		"tint": Color(0.06, 0.032, 0.025, 0.95),
		"story": "chapter_6",
	},
	7: {
		"numeral": "CHAPTER VII",
		"eyebrow": "PRE-GLACIAL HYPERBOREA · BOOK OF EIBON",
		"title": "THE THRESHOLD OF COMMORIOM",
		"sub": "Beneath the blue glacier and white mirages of Mount Voormithadreth, seal Eibon's Saturnian arch before the sleeper stirs.",
		"tint": Color(0.025, 0.042, 0.068, 0.95),
		"story": "chapter_7",
	},
	8: {
		"numeral": "CHAPTER VIII",
		"eyebrow": "MIDSUMMER EVE · HUNGARIAN MOUNTAINS",
		"title": "THE BLACK STONE OF STREGOICAVAR",
		"sub": "Kindle the ridge watch-fire, evade the monolith's sweeping shadow, and split von Junzt's northern seam before midnight.",
		"tint": Color(0.062, 0.024, 0.042, 0.95),
		"story": "chapter_8",
	},
}

var ui: ModalsUI
var _chapter_card: ColorRect
var _chap_numeral: Label
var _chap_eyebrow: Label
var _chap_title: Label
var _chap_sub: Label
var _chap_skip_hint: Label
var _chap_triptych: MignolaTriptychPanel
var _anim: Tween


func _init(modals_ui: ModalsUI) -> void:
	ui = modals_ui


func _build_chapter_card() -> void:
	_chapter_card = ColorRect.new()
	_chapter_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chapter_card.color = Color(0.02, 0.05, 0.065, 0.94)
	_chapter_card.visible = false
	_chapter_card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and GameState.chapter_transition_timer < 2.2:
			GameState.chapter_transition_timer = 0.0
			hide_chapter_card()
	)
	ui.add_child(_chapter_card)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_card.add_child(center)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	vb.add_theme_constant_override("separation", MenuStyle.GAP)
	center.add_child(vb)

	# Chapter line: ——— CHAPTER II ———
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", MenuStyle.PAD)
	vb.add_child(head)
	head.add_child(_rule())
	_chap_numeral = Label.new()
	_chap_numeral.text = "CHAPTER II"
	EditorialType.small_caps(_chap_numeral, "header", MenuStyle.COL_BRASS_HI, 5)
	head.add_child(_chap_numeral)
	head.add_child(_rule())

	_chap_title = Label.new()
	_chap_title.text = "THE SUBTERRANEAN SEA"
	_chap_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuStyle.style_label(_chap_title, "display", MenuStyle.COL_VELLUM)
	_chap_title.add_theme_font_override("font", EditorialType.serif())
	vb.add_child(_chap_title)

	_chap_eyebrow = Label.new()
	_chap_eyebrow.text = "BENEATH THE FIVE-POINTED VALVE"
	_chap_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EditorialType.small_caps(_chap_eyebrow, "caption", MenuStyle.COL_BRASS, 3)
	vb.add_child(_chap_eyebrow)

	vb.add_child(_gap(4))
	_chap_triptych = MignolaTriptychPanel.new()
	_chap_triptych.custom_minimum_size = Vector2(576, 152)
	_chap_triptych.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chap_triptych.set_story("chapter_2")
	vb.add_child(_chap_triptych)
	vb.add_child(_gap(4))

	vb.add_child(EditorialType.short_rule(72.0, MenuStyle.COL_BRASS))

	_chap_sub = Label.new()
	_chap_sub.text = "A warm phosphorescent ocean beneath four miles of ancient basalt."
	_chap_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chap_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chap_sub.custom_minimum_size = Vector2(520, 0)
	_chap_sub.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chap_sub.add_theme_constant_override("line_spacing", 4)
	MenuStyle.style_label(_chap_sub, "body", Color(MenuStyle.COL_VELLUM, 0.82))
	_chap_sub.add_theme_font_override("font", EditorialType.serif(false))
	vb.add_child(_chap_sub)

	_chap_skip_hint = Label.new()
	_chap_skip_hint.text = "Press Space / Click to continue"
	_chap_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuStyle.style_label(_chap_skip_hint, "micro", Color(MenuStyle.COL_VELLUM_DIM, 0.65))
	vb.add_child(_chap_skip_hint)


func _rule() -> Control:
	var rule := MenuStyle.divider(MenuStyle.COL_BRASS)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rule


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func refresh_hints() -> void:
	if _chap_skip_hint:
		_chap_skip_hint.text = ui.focus.hint(
			"Press %s / Click to continue" % GameState.key_label("dash"),
			"Press A or B to continue"
		)


func show_chapter_card() -> void:
	if not _chapter_card:
		return
	# Chapters without their own entry reuse the Chapter I card, as before.
	var card: Dictionary = CARDS.get(GameState.chapter, CARDS[1])
	_chapter_card.color = card["tint"]
	_chap_numeral.text = card["numeral"]
	_chap_eyebrow.text = card["eyebrow"]
	_chap_title.text = card["title"]
	_chap_sub.text = card["sub"]
	var vp := ui.get_viewport_rect().size if ui else Vector2(1280.0, 720.0)
	if vp.x <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := clampf(GameState.ui_text_scale, 1.0, 1.5)
	_chap_sub.custom_minimum_size.x = minf(vp.x - 96.0, minf(680.0, 520.0 * (1.0 + (s - 1.0) * 0.55)))
	MenuStyle.apply_text_scale(_chapter_card, s)
	refresh_hints()
	if _chap_triptych:
		_chap_triptych.set_story(card["story"])
	var was_hidden := not _chapter_card.visible
	_chapter_card.visible = true
	if was_hidden:
		# Counts as shown straight away; only the look fades in.
		if _anim and _anim.is_valid():
			_anim.kill()
		_chapter_card.modulate.a = 0.0
		_anim = ui.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_anim.tween_property(_chapter_card, "modulate:a", 1.0, FADE_IN)


func hide_chapter_card() -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	if _chapter_card:
		_chapter_card.visible = false
		_chapter_card.modulate.a = 1.0


func is_visible() -> bool:
	return _chapter_card != null and _chapter_card.visible


func get_chapter_triptych_story() -> String:
	return _chap_triptych.story_key if _chap_triptych else ""
