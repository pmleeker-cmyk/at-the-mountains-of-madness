class_name RpgStudyUI
extends Control
## Bespoke Detective RPG interface for Scene 1 (Professor's Study):
## - Exploration HUD: top-right room/date + Journal button, floating world labels with leader lines
## - Right-hand Dialogue Panel over a smooth dark gradient fade (room stays visible on the left)
## - Numbered choices with upfront 2d6 odds, mouse/keyboard/gamepad support, and visual dice result cards
## - RPG Journal showing Clues found, Skills (1-5), and Trust (0-5) with trust changes
## - End-of-scene transition card ("October 13, 1931, morning")

signal object_label_clicked(choice_id: String)
signal dialogue_choice_selected(choice_id: String)
signal dialogue_continue_pressed
signal journal_toggle_requested
signal save_and_quit_requested
signal end_card_finished

const STORY_FONT_SIZE := 24 # AGENTS.md: body text is at least 24 px at 1280x720
const CHOICE_FONT_SIZE := 24
const LABEL_FONT_SIZE := 15
const SPEAKER_FONT_SIZE := 14
const ODDS_FONT_SIZE := 15
const DICE_FONT_SIZE := 20

const COL_DIM_TEXT := Color(0.94, 0.90, 0.82, 0.48)
const COL_BRIGHT_TEXT := Color(0.95, 0.91, 0.83, 1.0)
const COL_ITALIC_TEXT := Color(0.92, 0.88, 0.78, 0.96)
const COL_PASS_BG := Color(0.06, 0.16, 0.14, 0.94)
const COL_PASS_BORDER := Color(0.42, 0.74, 0.64, 0.92)
const COL_FAIL_BG := Color(0.19, 0.07, 0.065, 0.94)
const COL_FAIL_BORDER := Color(0.82, 0.36, 0.30, 0.92)
const COL_CHOICE_HI_BG := Color(0.20, 0.16, 0.10, 0.90)
const COL_CHOICE_HI_BORDER := Color(0.84, 0.69, 0.36, 0.95)
const COL_DIE_FACE := Color(0.95, 0.92, 0.82, 1.0)
const COL_DIE_INK := Color(0.10, 0.08, 0.06, 1.0)

# Exploration HUD
var _explore_layer: Control
var _leader_canvas: Control
var _label_root: Control
var _room_title_lbl: Label
var _room_date_lbl: Label
var _journal_hud_btn: Button
var _journal_key_lbl: Label
var _explore_hint_holder: MarginContainer
var _world_label_nodes: Dictionary = {} # choice_id -> {"panel": PanelContainer, "btn": Button, "key_cap": PanelContainer, "lbl": Label}
var _leader_segments: Array[Dictionary] = []

# Right-hand Dialogue Panel
var _dialogue_layer: Control
var _dlg_room_title_lbl: Label
var _dlg_room_date_lbl: Label
var _transcript_scroll: ScrollContainer
var _transcript_vbox: VBoxContainer
var _choices_divider: Control
var _choices_vbox: VBoxContainer
var _continue_btn: Button
var _dlg_hint_lbl: Label
var _choice_rows: Array[Dictionary] = [] # {"choice_id": String, "btn": Button, "panel": PanelContainer, "num_lbl": Label, "text_lbl": Label}
var _highlighted_choice_idx: int = 0

# RPG Journal Overlay
var _journal_layer: ColorRect
var _journal_clues_vbox: VBoxContainer
var _journal_lead_lbl: Label
var _journal_skills_vbox: VBoxContainer
var _journal_trust_vbox: VBoxContainer
var _journal_close_btn: Button
var _journal_save_quit_btn: Button
var _journal_date_lbl: Label
var _journal_open: bool = false

# End-of-scene card ("October 13, 1931, morning")
var _end_card_layer: ColorRect
var _end_card_lbl: Label
var _end_card_hint_lbl: Label
var _end_card_active: bool = false
var _end_card_timer: float = 0.0
var _end_card_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_explore_hud()
	_build_dialogue_panel()
	_build_journal_overlay()
	_build_end_card()


func _build_explore_hud() -> void:
	_explore_layer = Control.new()
	_explore_layer.name = "RpgExploreHud"
	_explore_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_explore_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_explore_layer)

	_leader_canvas = Control.new()
	_leader_canvas.name = "LeaderLines"
	_leader_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_leader_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leader_canvas.draw.connect(_draw_leader_lines)
	_explore_layer.add_child(_leader_canvas)

	_label_root = Control.new()
	_label_root.name = "WorldLabels"
	_label_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explore_layer.add_child(_label_root)

	# Top-right header matching northwing-1-explore-the-study.jpg:
	# Room title (EB Garamond), Date/time (Inter), and [KEY] Journal button.
	var top_right := MarginContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.add_theme_constant_override("margin_top", 24)
	top_right.add_theme_constant_override("margin_right", 32)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explore_layer.add_child(top_right)

	var tr_vb := VBoxContainer.new()
	tr_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr_vb.add_theme_constant_override("separation", 4)
	tr_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(tr_vb)

	_room_title_lbl = Label.new()
	_room_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room_title_lbl.add_theme_font_override("font", EditorialType.serif(true))
	_room_title_lbl.add_theme_font_size_override("font_size", 32)
	_room_title_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	_room_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_room_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_room_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	tr_vb.add_child(_room_title_lbl)

	_room_date_lbl = Label.new()
	_room_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room_date_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_room_date_lbl.add_theme_font_size_override("font_size", 16)
	_room_date_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.86))
	_room_date_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_room_date_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_room_date_lbl.add_theme_constant_override("shadow_offset_y", 1)
	tr_vb.add_child(_room_date_lbl)

	var j_row := HBoxContainer.new()
	j_row.alignment = BoxContainer.ALIGNMENT_END
	j_row.add_theme_constant_override("separation", 8)
	tr_vb.add_child(j_row)

	var j_cap := PanelContainer.new()
	var j_sb := StyleBoxFlat.new()
	j_sb.bg_color = Color(MenuStyle.COL_INK, 0.82)
	j_sb.border_color = MenuStyle.COL_BRASS
	j_sb.set_border_width_all(1)
	j_sb.set_corner_radius_all(3)
	j_sb.content_margin_left = 7
	j_sb.content_margin_right = 7
	j_sb.content_margin_top = 2
	j_sb.content_margin_bottom = 2
	j_cap.add_theme_stylebox_override("panel", j_sb)
	j_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journal_key_lbl = Label.new()
	_journal_key_lbl.add_theme_font_override("font", EditorialType.sans(true))
	_journal_key_lbl.add_theme_font_size_override("font_size", 14)
	_journal_key_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	j_cap.add_child(_journal_key_lbl)
	j_row.add_child(j_cap)

	_journal_hud_btn = Button.new()
	_journal_hud_btn.name = "RpgHudJournalBtn"
	_journal_hud_btn.text = "Journal"
	_journal_hud_btn.flat = true
	_journal_hud_btn.focus_mode = Control.FOCUS_NONE
	_journal_hud_btn.add_theme_font_override("font", EditorialType.sans(false))
	_journal_hud_btn.add_theme_font_size_override("font_size", 18)
	_journal_hud_btn.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	_journal_hud_btn.add_theme_color_override("font_hover_color", MenuStyle.COL_BRASS_HI)
	_journal_hud_btn.pressed.connect(func(): journal_toggle_requested.emit())
	j_row.add_child(_journal_hud_btn)

	# Bottom-left live controls strip
	_explore_hint_holder = MarginContainer.new()
	_explore_hint_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_explore_hint_holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_explore_hint_holder.add_theme_constant_override("margin_left", 28)
	_explore_hint_holder.add_theme_constant_override("margin_bottom", 20)
	_explore_hint_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explore_layer.add_child(_explore_hint_holder)


func _build_dialogue_panel() -> void:
	_dialogue_layer = Control.new()
	_dialogue_layer.name = "RpgDialogueLayer"
	_dialogue_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_layer.visible = false
	add_child(_dialogue_layer)

	# Smooth horizontal dark fade: room completely clear on left, deep ink on right.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.40, 0.52, 0.64, 1.0])
	grad.colors = PackedColorArray([
		Color(0.03, 0.024, 0.018, 0.0),
		Color(0.03, 0.024, 0.018, 0.0),
		Color(0.03, 0.024, 0.018, 0.76),
		Color(0.03, 0.024, 0.018, 0.94),
		Color(0.025, 0.020, 0.015, 0.97),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 256
	gtex.height = 4
	var scrim := TextureRect.new()
	scrim.texture = gtex
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(scrim)

	# Top-left room title + date/time (matching northwing-2-talk-to-armitage.jpg)
	var top_left := MarginContainer.new()
	top_left.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	top_left.add_theme_constant_override("margin_left", 32)
	top_left.add_theme_constant_override("margin_top", 24)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(top_left)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 3)
	tl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(tl_vb)

	_dlg_room_title_lbl = Label.new()
	_dlg_room_title_lbl.add_theme_font_override("font", EditorialType.serif(true))
	_dlg_room_title_lbl.add_theme_font_size_override("font_size", 32)
	_dlg_room_title_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	_dlg_room_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_dlg_room_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_dlg_room_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	tl_vb.add_child(_dlg_room_title_lbl)

	_dlg_room_date_lbl = Label.new()
	_dlg_room_date_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_dlg_room_date_lbl.add_theme_font_size_override("font_size", 16)
	_dlg_room_date_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.86))
	_dlg_room_date_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_dlg_room_date_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_dlg_room_date_lbl.add_theme_constant_override("shadow_offset_y", 1)
	tl_vb.add_child(_dlg_room_date_lbl)

	# Right-hand dialogue column
	var right_margin := MarginContainer.new()
	right_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right_margin.anchor_left = 0.53
	right_margin.anchor_right = 1.0
	right_margin.anchor_top = 0.0
	right_margin.anchor_bottom = 1.0
	right_margin.offset_left = 0.0
	right_margin.offset_right = 0.0
	right_margin.offset_top = 0.0
	right_margin.offset_bottom = 0.0
	right_margin.add_theme_constant_override("margin_left", 26)
	right_margin.add_theme_constant_override("margin_right", 34)
	right_margin.add_theme_constant_override("margin_top", 36)
	right_margin.add_theme_constant_override("margin_bottom", 26)
	right_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(right_margin)

	var col_vb := VBoxContainer.new()
	col_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_vb.add_theme_constant_override("separation", 14)
	right_margin.add_child(col_vb)

	_transcript_scroll = ScrollContainer.new()
	_transcript_scroll.name = "RpgTranscriptScroll"
	_transcript_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_transcript_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_vb.add_child(_transcript_scroll)

	_transcript_vbox = VBoxContainer.new()
	_transcript_vbox.name = "RpgTranscriptVBox"
	_transcript_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript_vbox.add_theme_constant_override("separation", 14)
	_transcript_scroll.add_child(_transcript_vbox)

	_choices_divider = MenuStyle.divider(Color(MenuStyle.COL_BRASS, 0.55))
	col_vb.add_child(_choices_divider)

	_choices_vbox = VBoxContainer.new()
	_choices_vbox.name = "RpgChoicesVBox"
	_choices_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_vbox.add_theme_constant_override("separation", 8)
	col_vb.add_child(_choices_vbox)

	_continue_btn = Button.new()
	_continue_btn.name = "RpgContinueBtn"
	_continue_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_continue_btn.add_theme_font_size_override("font_size", 17)
	MenuStyle.style_button(_continue_btn)
	_continue_btn.pressed.connect(func(): dialogue_continue_pressed.emit())
	col_vb.add_child(_continue_btn)

	_dlg_hint_lbl = Label.new()
	_dlg_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dlg_hint_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_dlg_hint_lbl.add_theme_font_size_override("font_size", 13)
	_dlg_hint_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.62))
	col_vb.add_child(_dlg_hint_lbl)


func _build_journal_overlay() -> void:
	_journal_layer = ColorRect.new()
	_journal_layer.name = "RpgJournalOverlay"
	_journal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_journal_layer.color = Color(0.03, 0.024, 0.018, 0.84)
	_journal_layer.visible = false
	add_child(_journal_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_journal_layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1040, 590)
	card.add_theme_stylebox_override("panel", MenuStyle.card_style(MenuStyle.COL_BRASS, Color(0.075, 0.062, 0.048, 0.97)))
	center.add_child(card)
	MenuStyle.add_corner_ticks(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 14)
	card.add_child(root_vb)

	# Header
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 16)
	root_vb.add_child(head_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	head_row.add_child(title_vb)

	var j_title := Label.new()
	j_title.text = "FIELD JOURNAL"
	j_title.add_theme_font_override("font", EditorialType.serif(true))
	j_title.add_theme_font_size_override("font_size", 32)
	j_title.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	title_vb.add_child(j_title)

	_journal_date_lbl = Label.new()
	_journal_date_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_journal_date_lbl.add_theme_font_size_override("font_size", 15)
	_journal_date_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	title_vb.add_child(_journal_date_lbl)

	_journal_close_btn = Button.new()
	_journal_close_btn.name = "RpgJournalCloseBtn"
	_journal_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_journal_close_btn.add_theme_font_size_override("font_size", 15)
	MenuStyle.style_button_subtle(_journal_close_btn)
	_journal_close_btn.pressed.connect(func(): journal_toggle_requested.emit())
	head_row.add_child(_journal_close_btn)

	root_vb.add_child(MenuStyle.divider(MenuStyle.COL_BRASS))

	# Two-column content: Clues on left, Skills + Trust on right
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 28)
	root_vb.add_child(cols)

	# Left column: Clues found
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_stretch_ratio = 1.25
	left_vb.add_theme_constant_override("separation", 10)
	cols.add_child(left_vb)
	left_vb.add_child(MenuStyle.section_header("CLUES FOUND", MenuStyle.COL_BRASS_HI))

	var clues_scroll := ScrollContainer.new()
	clues_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	clues_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(clues_scroll)

	_journal_clues_vbox = VBoxContainer.new()
	_journal_clues_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_clues_vbox.add_theme_constant_override("separation", 12)
	clues_scroll.add_child(_journal_clues_vbox)

	_journal_lead_lbl = Label.new()
	_journal_lead_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_lead_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_journal_lead_lbl.add_theme_font_size_override("font_size", 14)
	_journal_lead_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_BRASS_HI, 0.85))
	left_vb.add_child(_journal_lead_lbl)

	# Right column: Skills & Trust
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_stretch_ratio = 1.0
	right_vb.add_theme_constant_override("separation", 16)
	cols.add_child(right_vb)

	var sk_box := VBoxContainer.new()
	sk_box.add_theme_constant_override("separation", 8)
	right_vb.add_child(sk_box)
	sk_box.add_child(MenuStyle.section_header("SKILLS (1–5)", MenuStyle.COL_BRASS_HI))
	_journal_skills_vbox = VBoxContainer.new()
	_journal_skills_vbox.add_theme_constant_override("separation", 6)
	sk_box.add_child(_journal_skills_vbox)

	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 8)
	right_vb.add_child(tr_box)
	tr_box.add_child(MenuStyle.section_header("TRUST (0–5)", MenuStyle.COL_BRASS_HI))
	_journal_trust_vbox = VBoxContainer.new()
	_journal_trust_vbox.add_theme_constant_override("separation", 6)
	tr_box.add_child(_journal_trust_vbox)

	root_vb.add_child(MenuStyle.divider(MenuStyle.COL_BRASS_DIM))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	root_vb.add_child(foot)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)

	_journal_save_quit_btn = Button.new()
	_journal_save_quit_btn.name = "RpgSaveQuitBtn"
	_journal_save_quit_btn.text = "SAVE & RETURN TO TITLE"
	_journal_save_quit_btn.focus_mode = Control.FOCUS_ALL
	_journal_save_quit_btn.add_theme_font_size_override("font_size", 15)
	MenuStyle.style_button(_journal_save_quit_btn)
	_journal_save_quit_btn.pressed.connect(func(): save_and_quit_requested.emit())
	foot.add_child(_journal_save_quit_btn)

	_journal_close_btn.focus_mode = Control.FOCUS_ALL
	_journal_close_btn.focus_neighbor_bottom = _journal_save_quit_btn.get_path()
	_journal_close_btn.focus_neighbor_top = _journal_save_quit_btn.get_path()
	_journal_close_btn.focus_neighbor_left = _journal_save_quit_btn.get_path()
	_journal_close_btn.focus_neighbor_right = _journal_save_quit_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_top = _journal_close_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_bottom = _journal_close_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_left = _journal_close_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_right = _journal_close_btn.get_path()


func _build_end_card() -> void:
	_end_card_layer = ColorRect.new()
	_end_card_layer.name = "RpgEndCard"
	_end_card_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_card_layer.color = Color(0.025, 0.020, 0.016, 1.0)
	_end_card_layer.visible = false
	add_child(_end_card_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_card_layer.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	center.add_child(vb)

	vb.add_child(EditorialType.short_rule(120.0, MenuStyle.COL_BRASS))

	_end_card_lbl = Label.new()
	_end_card_lbl.name = "RpgEndCardText"
	_end_card_lbl.text = "October 13, 1931, morning"
	_end_card_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_card_lbl.add_theme_font_override("font", EditorialType.serif(false))
	_end_card_lbl.add_theme_font_size_override("font_size", 42)
	_end_card_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	vb.add_child(_end_card_lbl)

	vb.add_child(EditorialType.short_rule(120.0, MenuStyle.COL_BRASS))

	_end_card_hint_lbl = Label.new()
	_end_card_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_card_hint_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_end_card_hint_lbl.add_theme_font_size_override("font_size", 14)
	_end_card_hint_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.55))
	vb.add_child(_end_card_hint_lbl)


# ---------------------------------------------------------------------------
# Live binding helpers (always read current InputMap bindings for keyboard & pad)
# ---------------------------------------------------------------------------

static func _action_prompt_key(action: String) -> String:
	if GameState.using_controller:
		if action == "interact":
			return "A"
		return GameState.pad_label(action)
	return GameState.key_label(action)


func refresh_hints() -> void:
	if _journal_key_lbl:
		_journal_key_lbl.text = _action_prompt_key("toggle_journal")
	if _journal_close_btn:
		_journal_close_btn.text = "CLOSE [%s]" % _action_prompt_key("toggle_journal")
	if _continue_btn:
		_continue_btn.text = "Continue  [%s]" % _action_prompt_key("interact")
	if _end_card_hint_lbl:
		_end_card_hint_lbl.text = "Press %s to continue" % _action_prompt_key("interact")
	_rebuild_explore_hints()


static func _walk_down_key_label() -> String:
	var fallback := ""
	for ev in InputMap.action_get_events("sneak"):
		if ev is InputEventKey:
			var ke := ev as InputEventKey
			var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			if code == 0:
				continue
			var name := OS.get_keycode_string(code).to_upper()
			if fallback == "":
				fallback = name
			if code != KEY_SHIFT:
				return name
	return fallback if fallback != "" else GameState.key_label("sneak")


func _rebuild_explore_hints() -> void:
	if _explore_hint_holder == null:
		return
	for c in _explore_hint_holder.get_children():
		_explore_hint_holder.remove_child(c)
		c.queue_free()
	var move_lbl := "LEFT STICK" if GameState.using_controller else "%s/%s/%s/%s" % [
		GameState.key_label("jump"),
		GameState.key_label("move_left"),
		_walk_down_key_label(),
		GameState.key_label("move_right"),
	]
	var pairs: Array = [
		[move_lbl, "Walk"],
		[_action_prompt_key("interact"), "Examine"],
		[_action_prompt_key("toggle_journal"), "Journal"],
		["START" if GameState.using_controller else "ESC", "Menu"],
	]
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", MenuStyle.strip_style(0.76, Color(MenuStyle.COL_BRASS, 0.32)))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(MenuStyle.hint_row(pairs))
	_explore_hint_holder.add_child(plate)


# ---------------------------------------------------------------------------
# Syncing UI from RpgState + Camera3D
# ---------------------------------------------------------------------------

func sync_from_state(rpg: RpgState, camera: Camera3D) -> void:
	if rpg == null or not rpg.active:
		visible = false
		return
	visible = true
	var title_txt := rpg.get_scene_title()
	var dt_txt := rpg.get_scene_datetime()
	_room_title_lbl.text = title_txt
	_room_date_lbl.text = dt_txt
	_dlg_room_title_lbl.text = title_txt
	_dlg_room_date_lbl.text = dt_txt
	_journal_date_lbl.text = "%s · %s" % [title_txt, dt_txt]

	refresh_hints()

	if _end_card_active:
		_explore_layer.visible = false
		_dialogue_layer.visible = false
		_journal_layer.visible = false
		return

	if rpg.is_room_explore_active():
		_dialogue_layer.visible = false
		_explore_layer.visible = not _journal_open
		update_world_labels(rpg, camera)
	else:
		_explore_layer.visible = false
		_dialogue_layer.visible = not _journal_open
		_rebuild_dialogue_view(rpg)

	if _journal_open:
		_rebuild_journal(rpg)


func update_world_labels(rpg: RpgState, camera: Camera3D) -> void:
	_leader_segments.clear()
	if rpg == null or not rpg.is_room_explore_active() or _journal_open or _end_card_active or camera == null:
		for entry in _world_label_nodes.values():
			(entry["panel"] as Control).visible = false
		_leader_canvas.queue_redraw()
		return

	var ppos := Vector2(rpg.player_x, rpg.player_z)
	var nearest := RpgStudyStage.nearest_usable_object(ppos, rpg)
	var nearest_id := String(nearest.get("choice_id", ""))
	var labeled := RpgStudyStage.visible_labeled_objects(ppos, rpg)
	var shown_ids: Dictionary = {}
	var vp := get_viewport_rect().size
	if vp.x <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var interact_key := _action_prompt_key("interact")

	for obj in labeled:
		var cid := String(obj["choice_id"])
		shown_ids[cid] = true
		var wpos: Vector3 = obj["world_pos"]
		if camera.is_position_behind(wpos):
			continue
		var screen_pt := camera.unproject_position(wpos)
		var entry := _ensure_world_label(cid, String(obj["label"]))
		var panel := entry["panel"] as PanelContainer
		var key_cap := entry["key_cap"] as PanelContainer
		var key_lbl := entry["key_lbl"] as Label
		var lbl := entry["lbl"] as Label
		var is_near := (cid == nearest_id)

		key_cap.visible = is_near
		key_lbl.text = interact_key
		lbl.text = String(obj["label"])
		lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM if is_near else Color(MenuStyle.COL_VELLUM, 0.85))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.05, 0.04, 0.90 if is_near else 0.78)
		sb.border_color = MenuStyle.COL_BRASS_HI if is_near else Color(MenuStyle.COL_BRASS, 0.55)
		sb.set_border_width_all(2 if is_near else 1)
		sb.content_margin_left = 12
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		panel.add_theme_stylebox_override("panel", sb)
		panel.visible = true

		var psize := panel.get_combined_minimum_size()
		var lx := clampf(screen_pt.x - psize.x * 0.5, 16.0, vp.x - psize.x - 16.0)
		var ly := clampf(screen_pt.y - psize.y - 44.0, 96.0, vp.y - psize.y - 84.0)
		panel.position = Vector2(lx, ly)
		_leader_segments.append({
			"from": Vector2(lx + psize.x * 0.5, ly + psize.y),
			"to": Vector2(screen_pt.x, screen_pt.y),
			"near": is_near,
		})

	for cid_k in _world_label_nodes.keys():
		if not shown_ids.has(cid_k):
			(_world_label_nodes[cid_k]["panel"] as Control).visible = false
	_leader_canvas.queue_redraw()


func _ensure_world_label(choice_id: String, label_text: String) -> Dictionary:
	if _world_label_nodes.has(choice_id):
		return _world_label_nodes[choice_id]
	var panel := PanelContainer.new()
	panel.name = "WorldLabel_" + choice_id
	_label_root.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)

	var key_cap := MenuStyle.keycap("E", MenuStyle.COL_BRASS_HI)
	var key_lbl := key_cap.get_node("Key") as Label
	hb.add_child(key_cap)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_override("font", EditorialType.sans(true))
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, empty)
	var cap_id := choice_id
	btn.pressed.connect(func(): object_label_clicked.emit(cap_id))
	panel.add_child(btn)

	var entry := {"panel": panel, "btn": btn, "key_cap": key_cap, "key_lbl": key_lbl, "lbl": lbl}
	_world_label_nodes[choice_id] = entry
	return entry


func _draw_leader_lines() -> void:
	for seg in _leader_segments:
		var col := Color(MenuStyle.COL_BRASS_HI, 0.85) if bool(seg["near"]) else Color(MenuStyle.COL_VELLUM, 0.42)
		_leader_canvas.draw_line(seg["from"] as Vector2, seg["to"] as Vector2, col, 1.5, true)
		_leader_canvas.draw_circle(seg["to"] as Vector2, 3.0, col)


# ---------------------------------------------------------------------------
# Dialogue Transcript & Choices Rendering
# ---------------------------------------------------------------------------

func _rebuild_dialogue_view(rpg: RpgState) -> void:
	for c in _transcript_vbox.get_children():
		_transcript_vbox.remove_child(c)
		c.queue_free()

	var entries: Array = rpg.transcript
	var total := entries.size()
	# Keep the latest narrative line (and any dice result immediately preceding it) bright;
	# dim all earlier lines, matching northwing-2-talk-to-armitage.jpg.
	var bright_from := maxi(0, total - 1)
	if total >= 2 and String((entries[total - 2] as Dictionary).get("kind", "")) == "check_result":
		bright_from = total - 2

	for i in range(total):
		var item: Dictionary = entries[i]
		var is_dim := i < bright_from
		if String(item.get("kind", "")) == "check_result":
			_add_check_result_widget(item["check"] as Dictionary, is_dim)
		else:
			_add_transcript_line_widget(item, is_dim)

	# Choices or Continue button
	for c in _choices_vbox.get_children():
		_choices_vbox.remove_child(c)
		c.queue_free()
	_choice_rows.clear()

	var choices: Array[Dictionary] = []
	if rpg.is_in_choice_group():
		choices = rpg.get_available_choices()
	if not choices.is_empty():
		_choices_divider.visible = true
		_choices_vbox.visible = true
		_continue_btn.visible = false
		_highlighted_choice_idx = clampi(_highlighted_choice_idx, 0, choices.size() - 1)
		for idx in range(choices.size()):
			_add_choice_widget(idx, choices[idx] as Dictionary, rpg)
		_apply_choice_highlight()
		if GameState.using_controller:
			_dlg_hint_lbl.text = "D-Pad / Stick Choose  ·  A Select"
		else:
			_dlg_hint_lbl.text = "1–%d / Click  ·  %s Confirm" % [choices.size(), _action_prompt_key("interact")]
	else:
		_choices_divider.visible = true
		_choices_vbox.visible = false
		_continue_btn.visible = true
		_continue_btn.text = "Continue  [%s]" % _action_prompt_key("interact")
		_dlg_hint_lbl.text = ""

	call_deferred("_scroll_transcript_bottom")


func _scroll_transcript_bottom() -> void:
	if is_instance_valid(_transcript_scroll):
		var vbar := _transcript_scroll.get_v_scroll_bar()
		if vbar:
			_transcript_scroll.scroll_vertical = int(vbar.max_value)


func _add_transcript_line_widget(item: Dictionary, dimmed: bool) -> void:
	var line_type := String(item.get("type", "examine"))
	var speaker := String(item.get("speaker", ""))
	var raw_text := String(item.get("text", ""))

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	box.modulate = Color(1.0, 1.0, 1.0, 0.46 if dimmed else 1.0)
	_transcript_vbox.add_child(box)

	if line_type == "says":
		var sp := Label.new()
		sp.text = RpgContentLoader.speaker_display_name(speaker).to_upper()
		sp.add_theme_font_override("font", EditorialType.spaced(2))
		sp.add_theme_font_size_override("font_size", SPEAKER_FONT_SIZE)
		sp.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		box.add_child(sp)

		var body := Label.new()
		body.text = "“%s”" % raw_text
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_font_override("font", EditorialType.serif(false))
		body.add_theme_font_size_override("font_size", STORY_FONT_SIZE)
		body.add_theme_color_override("font_color", COL_BRIGHT_TEXT)
		body.add_theme_constant_override("line_spacing", 3)
		box.add_child(body)
	else:
		# "thinks" and "examine" lines are in italics with no speaker name.
		var body := Label.new()
		body.text = raw_text
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_font_override("font", EditorialType.serif_italic())
		body.add_theme_font_size_override("font_size", STORY_FONT_SIZE)
		body.add_theme_color_override("font_color", COL_ITALIC_TEXT)
		body.add_theme_constant_override("line_spacing", 3)
		box.add_child(body)


func _add_check_result_widget(chk: Dictionary, dimmed: bool) -> void:
	var passed := bool(chk.get("passed", false))
	var d1 := int(chk.get("d1", 1))
	var d2 := int(chk.get("d2", 1))
	var sk_name := String(chk.get("skill_name", "Skill"))
	var sk_rank := int(chk.get("skill_rank", 1))
	var total := int(chk.get("sum", d1 + d2 + sk_rank))
	var diff := int(chk.get("difficulty", 8))

	var card := PanelContainer.new()
	card.name = "RpgDiceResultCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.modulate = Color(1.0, 1.0, 1.0, 0.55 if dimmed else 1.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PASS_BG if passed else COL_FAIL_BG
	sb.border_color = COL_PASS_BORDER if passed else COL_FAIL_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	_transcript_vbox.add_child(card)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	for die_val in [d1, d2]:
		var die_box := PanelContainer.new()
		die_box.custom_minimum_size = Vector2(36, 36)
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = COL_DIE_FACE
		dsb.border_color = Color(0.75, 0.68, 0.52, 1.0)
		dsb.set_border_width_all(1)
		dsb.set_corner_radius_all(5)
		die_box.add_theme_stylebox_override("panel", dsb)
		var dl := Label.new()
		dl.text = str(die_val)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl.add_theme_font_override("font", EditorialType.sans(true))
		dl.add_theme_font_size_override("font_size", DICE_FONT_SIZE)
		dl.add_theme_color_override("font_color", COL_DIE_INK)
		die_box.add_child(dl)
		hb.add_child(die_box)

	var sum_lbl := Label.new()
	sum_lbl.text = "+ %s %d = %d" % [sk_name, sk_rank, total]
	sum_lbl.add_theme_font_override("font", EditorialType.sans(true))
	sum_lbl.add_theme_font_size_override("font_size", 18)
	sum_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	hb.add_child(sum_lbl)

	var sp_mid := Control.new()
	sp_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp_mid)

	var verdict_lbl := Label.new()
	verdict_lbl.text = "%s (%d)" % ["Passed" if passed else "Failed", diff]
	verdict_lbl.add_theme_font_override("font", EditorialType.sans(true))
	verdict_lbl.add_theme_font_size_override("font_size", 18)
	verdict_lbl.add_theme_color_override("font_color", COL_PASS_BORDER if passed else COL_FAIL_BORDER)
	hb.add_child(verdict_lbl)


func _add_choice_widget(idx: int, ch: Dictionary, rpg: RpgState) -> void:
	var cid := String(ch.get("id", ""))
	var holder := PanelContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_vbox.add_child(holder)

	var btn := Button.new()
	btn.name = "RpgChoiceBtn_%d" % (idx + 1)
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, empty)
	var cap_idx := idx
	var cap_id := cid
	btn.mouse_entered.connect(func():
		_highlighted_choice_idx = cap_idx
		_apply_choice_highlight()
	)
	btn.pressed.connect(func(): dialogue_choice_selected.emit(cap_id))
	holder.add_child(btn)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	holder.add_child(pad)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	pad.add_child(row)

	var num_lbl := Label.new()
	num_lbl.text = str(idx + 1)
	num_lbl.custom_minimum_size = Vector2(20, 0)
	num_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num_lbl.add_theme_font_override("font", EditorialType.serif(false))
	num_lbl.add_theme_font_size_override("font_size", 22)
	num_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	row.add_child(num_lbl)

	var content_vb := VBoxContainer.new()
	content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_vb.add_theme_constant_override("separation", 2)
	row.add_child(content_vb)

	if ch.has("check") and ch["check"] is Dictionary:
		var chk: Dictionary = ch["check"]
		var sk := String(chk.get("skill", "fieldcraft"))
		var diff := int(chk.get("difficulty", 8))
		var rank := rpg.get_skill(sk)
		var odds_lbl := Label.new()
		odds_lbl.name = "RpgChoiceOdds_%d" % (idx + 1)
		odds_lbl.text = RpgDice.format_odds_label(sk, rank, diff)
		odds_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		odds_lbl.add_theme_font_override("font", EditorialType.sans(true))
		odds_lbl.add_theme_font_size_override("font_size", ODDS_FONT_SIZE)
		odds_lbl.add_theme_color_override("font_color", MenuStyle.COL_VERDIGRIS)
		content_vb.add_child(odds_lbl)

	var txt_lbl := Label.new()
	txt_lbl.text = String(ch.get("text", ""))
	txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_lbl.add_theme_font_override("font", EditorialType.serif(false))
	txt_lbl.add_theme_font_size_override("font_size", CHOICE_FONT_SIZE)
	txt_lbl.add_theme_color_override("font_color", COL_BRIGHT_TEXT)
	content_vb.add_child(txt_lbl)

	_choice_rows.append({
		"choice_id": cid,
		"panel": holder,
		"btn": btn,
		"num_lbl": num_lbl,
		"text_lbl": txt_lbl,
	})


func _apply_choice_highlight() -> void:
	for i in range(_choice_rows.size()):
		var r: Dictionary = _choice_rows[i]
		var panel := r["panel"] as PanelContainer
		var selected := (i == _highlighted_choice_idx)
		var sb := StyleBoxFlat.new()
		if selected:
			sb.bg_color = COL_CHOICE_HI_BG
			sb.border_color = COL_CHOICE_HI_BORDER
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(4)
		else:
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = Color(0, 0, 0, 0)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(4)
		panel.add_theme_stylebox_override("panel", sb)


func step_highlighted_choice(delta_idx: int) -> void:
	if _choice_rows.is_empty():
		return
	_highlighted_choice_idx = posmod(_highlighted_choice_idx + delta_idx, _choice_rows.size())
	_apply_choice_highlight()


func get_highlighted_choice_id() -> String:
	if _choice_rows.is_empty():
		return ""
	var idx := clampi(_highlighted_choice_idx, 0, _choice_rows.size() - 1)
	return String(_choice_rows[idx]["choice_id"])


func get_choice_id_by_index(idx: int) -> String:
	if idx < 0 or idx >= _choice_rows.size():
		return ""
	return String(_choice_rows[idx]["choice_id"])


func has_dialogue_choices() -> bool:
	return _dialogue_layer.visible and not _choice_rows.is_empty()


func is_dialogue_showing() -> bool:
	return _dialogue_layer.visible


# ---------------------------------------------------------------------------
# RPG Journal Rendering
# ---------------------------------------------------------------------------

func get_explore_hint_rect() -> Rect2:
	if _explore_hint_holder == null or not is_instance_valid(_explore_hint_holder):
		return Rect2()
	return _explore_hint_holder.get_global_rect()


func is_journal_open() -> bool:
	return _journal_open


func _journal_buttons() -> Array[Button]:
	var btns: Array[Button] = []
	if is_instance_valid(_journal_close_btn):
		btns.append(_journal_close_btn)
	if is_instance_valid(_journal_save_quit_btn):
		btns.append(_journal_save_quit_btn)
	return btns


func _step_journal_focus(step: int) -> void:
	var btns := _journal_buttons()
	if btns.is_empty():
		return
	var vp := get_viewport()
	var owner := vp.gui_get_focus_owner() if vp != null else null
	var idx := btns.find(owner)
	if idx < 0:
		btns[0].grab_focus()
	else:
		btns[posmod(idx + step, btns.size())].grab_focus()


func _activate_focused_journal_button() -> bool:
	var vp := get_viewport()
	var owner := vp.gui_get_focus_owner() if vp != null else null
	if owner == _journal_close_btn:
		journal_toggle_requested.emit()
		return true
	if owner == _journal_save_quit_btn:
		save_and_quit_requested.emit()
		return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or not _journal_open or _end_card_active:
		return
	var vp := get_viewport()
	if vp == null:
		return
	if event is InputEventJoypadButton and event.pressed:
		GameState.set_using_controller(true)
		refresh_hints()
		var jb := (event as InputEventJoypadButton).button_index
		match jb:
			JOY_BUTTON_A:
				if _activate_focused_journal_button():
					vp.set_input_as_handled()
			JOY_BUTTON_B, JOY_BUTTON_START:
				journal_toggle_requested.emit()
				vp.set_input_as_handled()
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
				_step_journal_focus(-1)
				vp.set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
				_step_journal_focus(1)
				vp.set_input_as_handled()
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_LEFT_Y or jm.axis == JOY_AXIS_LEFT_X) and absf(jm.axis_value) >= 0.65:
			var now_ms := Time.get_ticks_msec()
			if now_ms - int(get_meta("_journal_stick_ms", 0)) >= 220:
				set_meta("_journal_stick_ms", now_ms)
				GameState.set_using_controller(true)
				refresh_hints()
				_step_journal_focus(1 if jm.axis_value > 0.0 else -1)
			vp.set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if GameState.using_controller:
			GameState.set_using_controller(false)
			refresh_hints()
		if event.is_action_pressed("toggle_journal") or event.is_action_pressed("ui_cancel"):
			journal_toggle_requested.emit()
			vp.set_input_as_handled()
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right") or event.is_action_pressed("sneak"):
			_step_journal_focus(1)
			vp.set_input_as_handled()
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left") or event.is_action_pressed("jump"):
			_step_journal_focus(-1)
			vp.set_input_as_handled()
		elif event.is_action_pressed("ui_accept"):
			if _activate_focused_journal_button():
				vp.set_input_as_handled()


func set_journal_open(open_now: bool, rpg: RpgState, camera: Camera3D) -> void:
	_journal_open = open_now
	_journal_layer.visible = open_now
	if open_now and rpg != null:
		_rebuild_journal(rpg)
	sync_from_state(rpg, camera)
	if open_now:
		if is_instance_valid(_journal_close_btn):
			_journal_close_btn.grab_focus()
	else:
		var vp := get_viewport()
		var owner := vp.gui_get_focus_owner() if vp != null else null
		if owner != null and _journal_layer.is_ancestor_of(owner):
			owner.release_focus()


func _rebuild_journal(rpg: RpgState) -> void:
	for c in _journal_clues_vbox.get_children():
		_journal_clues_vbox.remove_child(c)
		c.queue_free()
	for c in _journal_skills_vbox.get_children():
		_journal_skills_vbox.remove_child(c)
		c.queue_free()
	for c in _journal_trust_vbox.get_children():
		_journal_trust_vbox.remove_child(c)
		c.queue_free()

	# Clues found
	if rpg.clues.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No clues recorded yet."
		empty_lbl.add_theme_font_override("font", EditorialType.serif_italic())
		empty_lbl.add_theme_font_size_override("font_size", STORY_FONT_SIZE)
		empty_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.62))
		_journal_clues_vbox.add_child(empty_lbl)
	else:
		for cid in rpg.clues:
			var cdef := rpg.get_clue_def(cid)
			var cpanel := PanelContainer.new()
			var csb := StyleBoxFlat.new()
			csb.bg_color = Color(0.12, 0.098, 0.075, 0.90)
			csb.border_color = Color(MenuStyle.COL_BRASS, 0.72)
			csb.set_border_width_all(1)
			csb.content_margin_left = 14
			csb.content_margin_right = 14
			csb.content_margin_top = 10
			csb.content_margin_bottom = 10
			cpanel.add_theme_stylebox_override("panel", csb)
			_journal_clues_vbox.add_child(cpanel)

			var cvb := VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 4)
			cpanel.add_child(cvb)

			var ctitle := Label.new()
			ctitle.text = String(cdef.get("title", cid))
			ctitle.add_theme_font_override("font", EditorialType.serif(true))
			ctitle.add_theme_font_size_override("font_size", 25)
			ctitle.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
			cvb.add_child(ctitle)

			var csum := Label.new()
			csum.text = String(cdef.get("summary", ""))
			csum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			csum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			csum.add_theme_font_override("font", EditorialType.serif(false))
			csum.add_theme_font_size_override("font_size", STORY_FONT_SIZE)
			csum.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
			cvb.add_child(csum)

	if rpg.clues.size() == 1:
		_journal_lead_lbl.text = "1 clue recorded — a lead. Two clues prove a conclusion."
	elif rpg.clues.size() >= 2:
		_journal_lead_lbl.text = "%d clues recorded. Two clues prove a conclusion." % rpg.clues.size()
	else:
		_journal_lead_lbl.text = "One clue is a lead. Two clues prove a conclusion."

	# Skills (1-5)
	for sk in RpgContentLoader.SKILL_ORDER:
		var rank := rpg.get_skill(sk)
		_journal_skills_vbox.add_child(_make_meter_row(
			RpgContentLoader.skill_display_name(sk),
			rank,
			5,
			0,
			MenuStyle.COL_BRASS
		))

	# Trust (0-5) + changes from start
	var trust_keys: Array = rpg.trust.keys()
	for tk_v in trust_keys:
		var tk := String(tk_v)
		var val := rpg.get_trust(tk)
		var delta := rpg.get_trust_delta_from_start(tk)
		_journal_trust_vbox.add_child(_make_meter_row(
			RpgContentLoader.speaker_display_name(tk),
			val,
			rpg.trust_max,
			delta,
			MenuStyle.COL_VERDIGRIS
		))


func _make_meter_row(name_txt: String, value: int, max_val: int, delta: int, fill_col: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var name_lbl := Label.new()
	name_lbl.text = name_txt
	name_lbl.custom_minimum_size = Vector2(150, 0)
	name_lbl.add_theme_font_override("font", EditorialType.sans(false))
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	row.add_child(name_lbl)

	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 5)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pips)

	for i in range(1, max_val + 1):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(16, 10)
		pip.color = fill_col if i <= value else Color(MenuStyle.COL_VELLUM, 0.16)
		pips.add_child(pip)

	var num_lbl := Label.new()
	num_lbl.text = "%d / %d" % [value, max_val]
	num_lbl.add_theme_font_override("font", EditorialType.sans(true))
	num_lbl.add_theme_font_size_override("font_size", 15)
	num_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.85))
	row.add_child(num_lbl)

	if delta != 0:
		var d_lbl := Label.new()
		d_lbl.text = "(+%d)" % delta if delta > 0 else "(%d)" % delta
		d_lbl.add_theme_font_override("font", EditorialType.sans(true))
		d_lbl.add_theme_font_size_override("font_size", 15)
		d_lbl.add_theme_color_override("font_color", COL_PASS_BORDER if delta > 0 else COL_FAIL_BORDER)
		row.add_child(d_lbl)

	return row


# ---------------------------------------------------------------------------
# End-of-Scene Card ("October 13, 1931, morning")
# ---------------------------------------------------------------------------

func show_end_card(text: String = "October 13, 1931, morning") -> void:
	_end_card_active = true
	_end_card_timer = 2.8
	_end_card_lbl.text = text
	_explore_layer.visible = false
	_dialogue_layer.visible = false
	_journal_layer.visible = false
	_journal_open = false
	_end_card_layer.visible = true
	if _end_card_tween and _end_card_tween.is_valid():
		_end_card_tween.kill()
	if DisplayServer.get_name() == "headless":
		_end_card_layer.modulate.a = 1.0
	else:
		_end_card_layer.modulate.a = 0.0
		_end_card_tween = create_tween()
		_end_card_tween.tween_property(_end_card_layer, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func is_end_card_showing() -> bool:
	return _end_card_active


func get_end_card_text() -> String:
	return _end_card_lbl.text if _end_card_lbl else ""


func dismiss_end_card() -> void:
	if not _end_card_active:
		return
	_end_card_active = false
	_end_card_timer = 0.0
	_end_card_layer.visible = false
	end_card_finished.emit()


func step_end_card(dt: float) -> void:
	if not _end_card_active:
		return
	_end_card_timer -= dt
	if _end_card_timer <= 0.0:
		dismiss_end_card()
