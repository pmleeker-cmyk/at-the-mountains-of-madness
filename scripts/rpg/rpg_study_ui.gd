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
signal clue_picker_selected(clue_id: String)
signal clue_picker_cancelled
signal journal_toggle_requested
signal save_and_quit_requested
signal room_transition_midpoint
signal room_transition_finished
signal end_card_finished

const CLUE_PICKER_BACK_ID := "__clue_back__"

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
var _dialogue_col_vb: VBoxContainer
var _dlg_room_title_lbl: Label
var _dlg_room_date_lbl: Label
var _transcript_scroll: ScrollContainer
var _transcript_vbox: VBoxContainer
var _last_transcript_ctrl: Control = null
var _choices_divider: Control
var _choices_header_lbl: Label
var _choices_scroll: ScrollContainer
var _choices_vbox: VBoxContainer
var _choices_more_lbl: Label
var _continue_btn: Button
var _dlg_hint_lbl: Label
var _choice_rows: Array[Dictionary] = [] # {"choice_id": String, "btn": Button, "panel": PanelContainer, "num_lbl": Label, "text_lbl": Label, "disabled": bool}
var _highlighted_choice_idx: int = 0
var _choice_window_top: int = 0
var _clue_picker_mode: bool = false
var _transcript_stick_bottom: bool = true
var _transcript_scroll_pending: int = 0
var _choices_layout_pending: int = 0
var _programmatic_scroll: bool = false

# RPG Journal Overlay
var _journal_layer: ColorRect
var _journal_clues_vbox: VBoxContainer
var _journal_lead_lbl: Label
var _journal_skills_vbox: VBoxContainer
var _journal_trust_vbox: VBoxContainer
var _journal_close_btn: Button
var _journal_save_quit_btn: Button
var _journal_quality_btn: Button
var _journal_date_lbl: Label
var _journal_open: bool = false
var _dlg_fade_tween: Tween

# Slow room-to-room transition curtain (title + new date and time)
var _transition_layer: ColorRect
var _transition_title_lbl: Label
var _transition_date_lbl: Label
var _transition_active: bool = false
var _transition_phase: int = 0 # 0=idle, 1=fade_in, 2=hold, 3=fade_out
var _transition_timer: float = 0.0
var _transition_swapped: bool = false

# End-of-scene card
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
	_build_transition_curtain()
	_build_end_card()


static func _make_corner_scrim(scrim_name: String, center_uv: Vector2, size_px: Vector2, preset: Control.LayoutPreset) -> TextureRect:
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var from_right := center_uv.x > 0.5
	for y in range(h):
		var v := float(y) / float(h - 1)
		for x in range(w):
			var u := float(x) / float(w - 1)
			var dx := (1.0 - u) if from_right else u
			var dy := v
			# Smooth elliptical distance that reaches 1.0 strictly before the inner edges (dx=0.92 or dy=0.90)
			var d := sqrt((dx / 0.92) * (dx / 0.92) + (dy / 0.90) * (dy / 0.90))
			var a := 0.0
			if d < 1.0:
				var t := 1.0 - d
				# Cubic ease-in-out falloff so opacity dissolves imperceptibly to 0 before every border
				a = 0.84 * (t * t * (3.0 - 2.0 * t)) * (0.45 + 0.55 * t)
			img.set_pixel(x, y, Color(0.018, 0.015, 0.012, clampf(a, 0.0, 1.0)))
	var itex := ImageTexture.create_from_image(img)
	var tr := TextureRect.new()
	tr.name = scrim_name
	tr.texture = itex
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = size_px
	tr.set_anchors_and_offsets_preset(preset)
	if preset == Control.PRESET_TOP_RIGHT:
		tr.offset_left = -size_px.x
		tr.offset_right = 0.0
		tr.offset_top = 0.0
		tr.offset_bottom = size_px.y
	else:
		tr.offset_left = 0.0
		tr.offset_right = size_px.x
		tr.offset_top = 0.0
		tr.offset_bottom = size_px.y
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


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

	# Soft quiet dark corner wash behind top-right room title & date (reaches 0 alpha well before every border)
	_explore_layer.add_child(_make_corner_scrim("RpgExploreHeaderBackdrop", Vector2(1.0, 0.0), Vector2(560.0, 220.0), Control.PRESET_TOP_RIGHT))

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
	_room_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_room_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_room_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	tr_vb.add_child(_room_title_lbl)

	_room_date_lbl = Label.new()
	_room_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room_date_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_room_date_lbl.add_theme_font_size_override("font_size", 16)
	_room_date_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.88))
	_room_date_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_room_date_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_room_date_lbl.add_theme_constant_override("shadow_offset_y", 1)
	tr_vb.add_child(_room_date_lbl)

	var j_row := HBoxContainer.new()
	j_row.alignment = BoxContainer.ALIGNMENT_END
	j_row.add_theme_constant_override("separation", 8)
	tr_vb.add_child(j_row)

	var j_cap := PanelContainer.new()
	var j_sb := StyleBoxFlat.new()
	j_sb.bg_color = Color(MenuStyle.COL_INK, 0.84)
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
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.52, 0.63, 1.0])
	grad.colors = PackedColorArray([
		Color(0.022, 0.018, 0.014, 0.0),
		Color(0.022, 0.018, 0.014, 0.0),
		Color(0.022, 0.018, 0.014, 0.78),
		Color(0.022, 0.018, 0.014, 0.94),
		Color(0.018, 0.015, 0.012, 0.97),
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

	# Quiet dark corner backdrop behind top-left room name & date so it stays legible over bright glass or books
	_dialogue_layer.add_child(_make_corner_scrim("RpgDlgHeaderBackdrop", Vector2(0.0, 0.0), Vector2(560.0, 220.0), Control.PRESET_TOP_LEFT))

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
	_dlg_room_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_dlg_room_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_dlg_room_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	tl_vb.add_child(_dlg_room_title_lbl)

	_dlg_room_date_lbl = Label.new()
	_dlg_room_date_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_dlg_room_date_lbl.add_theme_font_size_override("font_size", 16)
	_dlg_room_date_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.90))
	_dlg_room_date_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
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
	col_vb.add_theme_constant_override("separation", 12)
	right_margin.add_child(col_vb)
	_dialogue_col_vb = col_vb

	_transcript_scroll = ScrollContainer.new()
	_transcript_scroll.name = "RpgTranscriptScroll"
	_transcript_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_transcript_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_transcript_scroll.size_flags_stretch_ratio = 1.0
	_transcript_scroll.custom_minimum_size = Vector2(0.0, 165.0)
	col_vb.add_child(_transcript_scroll)

	_transcript_vbox = VBoxContainer.new()
	_transcript_vbox.name = "RpgTranscriptVBox"
	_transcript_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript_vbox.add_theme_constant_override("separation", 14)
	_transcript_scroll.add_child(_transcript_vbox)

	_choices_divider = MenuStyle.divider(Color(MenuStyle.COL_BRASS, 0.55))
	col_vb.add_child(_choices_divider)

	_choices_header_lbl = Label.new()
	_choices_header_lbl.name = "RpgChoicesHeader"
	_choices_header_lbl.visible = false
	_choices_header_lbl.add_theme_font_override("font", EditorialType.spaced(2))
	_choices_header_lbl.add_theme_font_size_override("font_size", 14)
	_choices_header_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	col_vb.add_child(_choices_header_lbl)

	_choices_scroll = ScrollContainer.new()
	_choices_scroll.name = "RpgChoicesScroll"
	_choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choices_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_scroll.size_flags_vertical = Control.SIZE_SHRINK_END
	col_vb.add_child(_choices_scroll)

	_choices_vbox = VBoxContainer.new()
	_choices_vbox.name = "RpgChoicesVBox"
	_choices_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_vbox.add_theme_constant_override("separation", 8)
	_choices_scroll.add_child(_choices_vbox)

	_choices_more_lbl = Label.new()
	_choices_more_lbl.name = "RpgChoicesMoreHint"
	_choices_more_lbl.visible = false
	_choices_more_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choices_more_lbl.add_theme_font_override("font", EditorialType.sans(true))
	_choices_more_lbl.add_theme_font_size_override("font_size", 13)
	_choices_more_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	col_vb.add_child(_choices_more_lbl)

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

	# Keep transcript pinned cleanly to the bottom whenever layout or size changes (zero flicker)
	resized.connect(_on_dialogue_layout_changed)
	_dialogue_col_vb.resized.connect(_on_dialogue_layout_changed)
	_transcript_scroll.resized.connect(_on_transcript_area_changed)
	_transcript_vbox.minimum_size_changed.connect(_on_transcript_area_changed)
	var t_vbar := _transcript_scroll.get_v_scroll_bar()
	if t_vbar != null:
		t_vbar.changed.connect(_on_transcript_vbar_changed)
		t_vbar.value_changed.connect(_on_transcript_vbar_value_changed)
	_choices_scroll.resized.connect(_on_choices_area_changed)
	var c_vbar := _choices_scroll.get_v_scroll_bar()
	if c_vbar != null:
		c_vbar.value_changed.connect(_on_choices_scroll_value_changed)
		c_vbar.changed.connect(_on_choices_scroll_vbar_changed)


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

	_journal_quality_btn = Button.new()
	_journal_quality_btn.name = "RpgQualityBtn"
	_journal_quality_btn.focus_mode = Control.FOCUS_ALL
	_journal_quality_btn.add_theme_font_size_override("font_size", 15)
	MenuStyle.style_button_subtle(_journal_quality_btn)
	_journal_quality_btn.pressed.connect(_toggle_graphics_quality)
	foot.add_child(_journal_quality_btn)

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
	_journal_close_btn.focus_neighbor_top = _journal_quality_btn.get_path()
	_journal_close_btn.focus_neighbor_left = _journal_quality_btn.get_path()
	_journal_close_btn.focus_neighbor_right = _journal_save_quit_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_top = _journal_close_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_bottom = _journal_quality_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_left = _journal_quality_btn.get_path()
	_journal_save_quit_btn.focus_neighbor_right = _journal_close_btn.get_path()
	_journal_quality_btn.focus_neighbor_top = _journal_save_quit_btn.get_path()
	_journal_quality_btn.focus_neighbor_bottom = _journal_close_btn.get_path()
	_journal_quality_btn.focus_neighbor_left = _journal_close_btn.get_path()
	_journal_quality_btn.focus_neighbor_right = _journal_save_quit_btn.get_path()
	_refresh_quality_button_text()


func _build_transition_curtain() -> void:
	_transition_layer = ColorRect.new()
	_transition_layer.name = "RpgRoomTransition"
	_transition_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_layer.color = Color(0.022, 0.018, 0.014, 1.0)
	_transition_layer.visible = false
	_transition_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_transition_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_layer.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	vb.add_child(EditorialType.short_rule(110.0, MenuStyle.COL_BRASS))

	_transition_title_lbl = Label.new()
	_transition_title_lbl.name = "RpgTransitionTitle"
	_transition_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_transition_title_lbl.add_theme_font_override("font", EditorialType.serif(true))
	_transition_title_lbl.add_theme_font_size_override("font_size", 40)
	_transition_title_lbl.add_theme_color_override("font_color", MenuStyle.COL_VELLUM)
	vb.add_child(_transition_title_lbl)

	_transition_date_lbl = Label.new()
	_transition_date_lbl.name = "RpgTransitionDate"
	_transition_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_transition_date_lbl.add_theme_font_override("font", EditorialType.sans(false))
	_transition_date_lbl.add_theme_font_size_override("font_size", 18)
	_transition_date_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	vb.add_child(_transition_date_lbl)

	vb.add_child(EditorialType.short_rule(110.0, MenuStyle.COL_BRASS))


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
		var was_dlg := _dialogue_layer.visible
		_explore_layer.visible = false
		_dialogue_layer.visible = not _journal_open
		if _dialogue_layer.visible and not was_dlg:
			if _dlg_fade_tween and _dlg_fade_tween.is_valid():
				_dlg_fade_tween.kill()
			if DisplayServer.get_name() == "headless":
				_dialogue_layer.modulate.a = 1.0
			else:
				_dialogue_layer.modulate.a = 0.0
				_dlg_fade_tween = create_tween()
				_dlg_fade_tween.tween_property(_dialogue_layer, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_rebuild_dialogue_view(rpg)

	_refresh_quality_button_text()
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

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(_dialogue_layer) or not _dialogue_layer.visible:
		return
	if _choices_layout_pending > 0:
		_choices_layout_pending -= 1
		_fit_choices_scroll_height()
	if _transcript_scroll_pending > 0:
		_transcript_scroll_pending -= 1
		_scroll_transcript_bottom()


func _on_dialogue_layout_changed() -> void:
	if not is_instance_valid(_dialogue_layer) or not _dialogue_layer.visible:
		return
	_choices_layout_pending = maxi(_choices_layout_pending, 2)
	if _transcript_stick_bottom:
		_transcript_scroll_pending = maxi(_transcript_scroll_pending, 2)
		_scroll_transcript_bottom()


func _on_transcript_area_changed() -> void:
	if not is_instance_valid(_dialogue_layer) or not _dialogue_layer.visible:
		return
	if _transcript_stick_bottom:
		_transcript_scroll_pending = maxi(_transcript_scroll_pending, 2)
		_scroll_transcript_bottom()


func _on_transcript_vbar_changed() -> void:
	if not is_instance_valid(_dialogue_layer) or not _dialogue_layer.visible:
		return
	if _transcript_stick_bottom or _transcript_scroll_pending > 0:
		_scroll_transcript_bottom()


func _on_transcript_vbar_value_changed(_val: float) -> void:
	if _programmatic_scroll or _transcript_scroll_pending > 0:
		return
	if not is_instance_valid(_transcript_scroll):
		return
	var vbar := _transcript_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	var at_bottom := (vbar.value + vbar.page) >= (vbar.max_value - 6.0)
	_transcript_stick_bottom = at_bottom


func _on_choices_area_changed() -> void:
	if not is_instance_valid(_dialogue_layer) or not _dialogue_layer.visible:
		return
	_update_choices_more_indicator()
	if _transcript_stick_bottom:
		_transcript_scroll_pending = maxi(_transcript_scroll_pending, 2)
		_scroll_transcript_bottom()


func _on_choices_scroll_value_changed(_val: float) -> void:
	if _programmatic_scroll:
		return
	_update_choices_more_indicator()


func _on_choices_scroll_vbar_changed() -> void:
	_update_choices_more_indicator()


func _rebuild_dialogue_view(rpg: RpgState) -> void:
	for c in _transcript_vbox.get_children():
		_transcript_vbox.remove_child(c)
		c.queue_free()
	_last_transcript_ctrl = null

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

	# Choices, Show-Clue Picker, or Continue button
	for c in _choices_vbox.get_children():
		_choices_vbox.remove_child(c)
		c.queue_free()
	_choice_rows.clear()
	_clue_picker_mode = false
	_choice_window_top = 0

	if rpg.clue_picker_open and rpg.can_show_clue_now():
		_clue_picker_mode = true
		var talk_who := rpg.get_current_talk_person()
		_choices_divider.visible = true
		_choices_header_lbl.visible = true
		_choices_header_lbl.text = "SHOW FROM JOURNAL — %s" % RpgContentLoader.speaker_display_name(talk_who).to_upper()
		_choices_scroll.visible = true
		_choices_vbox.visible = true
		_choices_more_lbl.visible = false
		_continue_btn.visible = false
		var row_idx := 0
		for cid in rpg.clues:
			var already_shown := rpg.is_clue_shown_in_scene(talk_who, cid)
			var cdef := rpg.get_clue_display_def(cid)
			_add_clue_picker_row(row_idx, cid, String(cdef.get("title", cid)), already_shown)
			row_idx += 1
		_add_clue_picker_row(row_idx, CLUE_PICKER_BACK_ID, "Back", false, true)
		_highlighted_choice_idx = _first_enabled_choice_idx()
		_apply_choice_highlight()
		if GameState.using_controller:
			_dlg_hint_lbl.text = "D-Pad / Stick Choose  ·  A Show  ·  B Back"
		else:
			_dlg_hint_lbl.text = "1–%d / Click  ·  %s Show  ·  ESC Back" % [_choice_rows.size(), _action_prompt_key("interact")]
	else:
		_choices_header_lbl.visible = false
		var choices: Array[Dictionary] = []
		if rpg.is_in_choice_group():
			choices = rpg.get_available_choices()
		if not choices.is_empty():
			_choices_divider.visible = true
			_choices_scroll.visible = true
			_choices_vbox.visible = true
			_choices_more_lbl.visible = false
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
			_choices_scroll.visible = false
			_choices_vbox.visible = false
			_choices_more_lbl.visible = false
			_choices_scroll.custom_minimum_size = Vector2.ZERO
			_continue_btn.visible = true
			_continue_btn.text = "Continue  [%s]" % _action_prompt_key("interact")
			_dlg_hint_lbl.text = ""

	# Pin transcript to bottom immediately AND across the next layout frames (zero flicker)
	_transcript_stick_bottom = true
	_choices_layout_pending = 3
	_transcript_scroll_pending = 3
	_fit_choices_scroll_height()
	_scroll_transcript_bottom()
	call_deferred("_fit_choices_scroll_height")
	call_deferred("_scroll_transcript_bottom")


func _row_height(panel: Control) -> float:
	if not is_instance_valid(panel):
		return 0.0
	var h := panel.size.y
	var min_h := panel.get_combined_minimum_size().y
	if h < 1.0:
		return min_h
	return maxf(h, min_h)


func _fit_choices_scroll_height() -> void:
	if not is_instance_valid(_choices_scroll) or not _choices_scroll.visible or _choice_rows.is_empty():
		if is_instance_valid(_choices_more_lbl):
			_choices_more_lbl.visible = false
		return
	var vp_h := get_viewport_rect().size.y
	if vp_h <= 0.0:
		vp_h = 720.0
	var col_h := _dialogue_col_vb.size.y if (is_instance_valid(_dialogue_col_vb) and _dialogue_col_vb.size.y > 100.0) else (vp_h - 62.0)

	# Guarantee enough transcript height so the ENTIRE last spoken line stays completely visible.
	var last_h := 135.0
	if is_instance_valid(_last_transcript_ctrl):
		last_h = maxf(_last_transcript_ctrl.size.y, _last_transcript_ctrl.get_combined_minimum_size().y)
	var min_transcript_h := clampf(maxf(168.0, last_h + 26.0), 168.0, col_h * 0.54)

	var col_sep := float(_dialogue_col_vb.get_theme_constant("separation")) if is_instance_valid(_dialogue_col_vb) else 12.0
	var header_h := (_choices_header_lbl.get_combined_minimum_size().y + col_sep) if _choices_header_lbl.visible else 0.0
	var hint_h := (_dlg_hint_lbl.get_combined_minimum_size().y + col_sep) if _dlg_hint_lbl.text != "" else 0.0
	var base_overhead := 2.0 + col_sep * 2.0 + header_h + hint_h
	var max_no_more := maxf(108.0, col_h - base_overhead - min_transcript_h)

	var sep := float(_choices_vbox.get_theme_constant("separation"))
	var n := _choice_rows.size()
	var heights: PackedFloat32Array = PackedFloat32Array()
	var tops: PackedFloat32Array = PackedFloat32Array()
	heights.resize(n)
	tops.resize(n)
	var y_acc := 0.0
	for i in range(n):
		var panel := _choice_rows[i]["panel"] as Control
		var rh := _row_height(panel)
		heights[i] = rh
		tops[i] = panel.position.y if (panel.size.y >= 1.0 and panel.position.y >= 0.0) else y_acc
		y_acc += rh + (sep if i < n - 1 else 0.0)
	var total_all_h := y_acc

	# Case 1: Every choice fits whole without scrolling.
	if total_all_h <= max_no_more + 0.5:
		_choices_more_lbl.visible = false
		_choice_window_top = 0
		_choices_scroll.custom_minimum_size = Vector2(0.0, ceilf(total_all_h))
		_programmatic_scroll = true
		_choices_scroll.scroll_vertical = 0
		_programmatic_scroll = false
		if _transcript_stick_bottom:
			_scroll_transcript_bottom()
		return

	# Case 2: Choices must scroll — show WHOLE rows only and display a clear indicator beneath.
	_choices_more_lbl.visible = true
	var more_h := maxf(20.0, _choices_more_lbl.get_combined_minimum_size().y) + col_sep
	var max_with_more := maxf(108.0, max_no_more - more_h)

	var hi := clampi(_highlighted_choice_idx, 0, n - 1)
	var top := clampi(_choice_window_top, 0, n - 1)
	if hi < top:
		top = hi

	# Find the largest whole-row window [top .. end] that fits inside max_with_more.
	var end_idx := top
	var win_h := heights[top]
	while end_idx + 1 < n and (win_h + sep + heights[end_idx + 1]) <= max_with_more + 0.5:
		end_idx += 1
		win_h += sep + heights[end_idx]

	# If highlighted choice is below the window, advance `top` so `hi` sits whole at the bottom.
	if hi > end_idx:
		end_idx = hi
		top = hi
		win_h = heights[hi]
		while top - 1 >= 0 and (win_h + sep + heights[top - 1]) <= max_with_more + 0.5:
			top -= 1
			win_h += sep + heights[top]

	_choice_window_top = top
	_choices_scroll.custom_minimum_size = Vector2(0.0, ceilf(win_h))
	_programmatic_scroll = true
	_choices_scroll.scroll_vertical = int(round(tops[top]))
	_programmatic_scroll = false
	_set_choices_more_text(top, n - 1 - end_idx)
	if _transcript_stick_bottom:
		_transcript_scroll_pending = maxi(_transcript_scroll_pending, 2)
		_scroll_transcript_bottom()


func _set_choices_more_text(above_count: int, below_count: int) -> void:
	if not is_instance_valid(_choices_more_lbl):
		return
	if above_count > 0 and below_count > 0:
		_choices_more_lbl.text = "▲  %d more above   ·   ▼  %d more below" % [above_count, below_count]
		_choices_more_lbl.visible = true
	elif below_count > 0:
		_choices_more_lbl.text = "▼  %d more %s below" % [below_count, "choice" if below_count == 1 else "choices"]
		_choices_more_lbl.visible = true
	elif above_count > 0:
		_choices_more_lbl.text = "▲  %d more above" % above_count
		_choices_more_lbl.visible = true
	else:
		_choices_more_lbl.visible = false


func _update_choices_more_indicator() -> void:
	if not is_instance_valid(_choices_scroll) or not _choices_scroll.visible or _choice_rows.is_empty():
		return
	var view_h := _choices_scroll.size.y
	if view_h <= 1.0:
		return
	var top_y := float(_choices_scroll.scroll_vertical)
	var bot_y := top_y + view_h
	var above := 0
	var below := 0
	for r in _choice_rows:
		var panel := r["panel"] as Control
		if not is_instance_valid(panel) or panel.size.y <= 0.5:
			continue
		if panel.position.y < top_y - 2.0:
			above += 1
		elif panel.position.y + panel.size.y > bot_y + 2.0:
			below += 1
	_set_choices_more_text(above, below)


func _ensure_highlighted_choice_visible() -> void:
	if not is_instance_valid(_choices_scroll) or _choice_rows.is_empty():
		return
	_fit_choices_scroll_height()


func _scroll_transcript_bottom() -> void:
	if not is_instance_valid(_transcript_scroll):
		return
	var vbar := _transcript_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	_programmatic_scroll = true
	var target := int(ceil(vbar.max_value))
	if is_instance_valid(_last_transcript_ctrl) and _transcript_scroll.size.y > 1.0:
		var last_bot := _last_transcript_ctrl.position.y + _last_transcript_ctrl.size.y
		var need := int(ceil(last_bot - _transcript_scroll.size.y))
		if need > target:
			target = need
	_transcript_scroll.scroll_vertical = maxi(0, target)
	_programmatic_scroll = false


func get_last_transcript_control() -> Control:
	return _last_transcript_ctrl


func _add_transcript_line_widget(item: Dictionary, dimmed: bool) -> void:
	var line_type := String(item.get("type", "examine"))
	var speaker := String(item.get("speaker", ""))
	var raw_text := String(item.get("text", ""))

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	box.modulate = Color(1.0, 1.0, 1.0, 0.46 if dimmed else 1.0)
	_transcript_vbox.add_child(box)
	_last_transcript_ctrl = box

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
	card.modulate = Color(1.0, 1.0, 1.0, 0.52 if dimmed else 1.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PASS_BG if passed else COL_FAIL_BG
	sb.border_color = COL_PASS_BORDER if passed else COL_FAIL_BORDER
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	_transcript_vbox.add_child(card)
	_last_transcript_ctrl = card

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	for die_val in [d1, d2]:
		var die_box := PanelContainer.new()
		die_box.custom_minimum_size = Vector2(38, 38)
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = COL_DIE_FACE
		dsb.border_color = Color(0.68, 0.60, 0.44, 1.0)
		dsb.border_width_left = 1
		dsb.border_width_top = 1
		dsb.border_width_right = 2
		dsb.border_width_bottom = 3
		dsb.set_corner_radius_all(6)
		dsb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		dsb.shadow_size = 2
		dsb.shadow_offset = Vector2(0, 1)
		die_box.add_theme_stylebox_override("panel", dsb)
		var dl := Label.new()
		dl.text = str(die_val)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl.add_theme_font_override("font", EditorialType.serif(true))
		dl.add_theme_font_size_override("font_size", DICE_FONT_SIZE + 2)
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

	var badge := PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.09, 0.25, 0.21, 0.90) if passed else Color(0.28, 0.09, 0.08, 0.90)
	bsb.border_color = Color(COL_PASS_BORDER, 0.72) if passed else Color(COL_FAIL_BORDER, 0.72)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(3)
	bsb.content_margin_left = 10
	bsb.content_margin_right = 10
	bsb.content_margin_top = 3
	bsb.content_margin_bottom = 3
	badge.add_theme_stylebox_override("panel", bsb)
	var verdict_lbl := Label.new()
	verdict_lbl.text = "%s (%d)" % ["Passed" if passed else "Failed", diff]
	verdict_lbl.add_theme_font_override("font", EditorialType.sans(true))
	verdict_lbl.add_theme_font_size_override("font_size", 16)
	verdict_lbl.add_theme_color_override("font_color", COL_PASS_BORDER if passed else COL_FAIL_BORDER)
	badge.add_child(verdict_lbl)
	hb.add_child(badge)


func _add_choice_widget(idx: int, ch: Dictionary, rpg: RpgState) -> void:
	var cid := String(ch.get("id", ""))
	var is_clue_unlocked := RpgContentLoader.choice_requires_clue(ch)
	var is_show_clue := bool(ch.get("is_show_clue_action", false))
	var holder := PanelContainer.new()
	holder.name = "RpgChoiceRow_" + cid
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
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	holder.add_child(pad)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	pad.add_child(row)

	var num_lbl := Label.new()
	num_lbl.text = str(idx + 1)
	num_lbl.custom_minimum_size = Vector2(22, 0)
	num_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num_lbl.add_theme_font_override("font", EditorialType.serif(true))
	num_lbl.add_theme_font_size_override("font_size", 23)
	num_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
	row.add_child(num_lbl)

	# JOB_2_NOTES.md §1: Small accent-color mark on choices unlocked by a clue (never names the clue).
	if is_clue_unlocked:
		var mark := Label.new()
		mark.name = "RpgClueChoiceMark"
		mark.text = "◆"
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_theme_font_override("font", EditorialType.sans(true))
		mark.add_theme_font_size_override("font_size", 15)
		mark.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI)
		row.add_child(mark)

	var content_vb := VBoxContainer.new()
	content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_vb.add_theme_constant_override("separation", 4)
	row.add_child(content_vb)

	if ch.has("check") and ch["check"] is Dictionary:
		var chk: Dictionary = ch["check"]
		var sk := String(chk.get("skill", "fieldcraft"))
		var diff := int(chk.get("difficulty", 8))
		var rank := rpg.get_skill(sk)
		var odds_pill := PanelContainer.new()
		odds_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		odds_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var osb := StyleBoxFlat.new()
		osb.bg_color = Color(0.055, 0.135, 0.125, 0.86)
		osb.border_color = Color(MenuStyle.COL_VERDIGRIS, 0.60)
		osb.set_border_width_all(1)
		osb.set_corner_radius_all(3)
		osb.content_margin_left = 8
		osb.content_margin_right = 9
		osb.content_margin_top = 2
		osb.content_margin_bottom = 2
		odds_pill.add_theme_stylebox_override("panel", osb)
		var odds_lbl := Label.new()
		odds_lbl.name = "RpgChoiceOdds_%d" % (idx + 1)
		odds_lbl.text = RpgDice.format_odds_label(sk, rank, diff)
		odds_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		odds_lbl.add_theme_font_override("font", EditorialType.sans(true))
		odds_lbl.add_theme_font_size_override("font_size", ODDS_FONT_SIZE)
		odds_lbl.add_theme_color_override("font_color", Color(0.58, 0.88, 0.78))
		odds_pill.add_child(odds_lbl)
		content_vb.add_child(odds_pill)

	var txt_lbl := Label.new()
	txt_lbl.text = String(ch.get("text", ""))
	txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_lbl.add_theme_font_override("font", EditorialType.serif_italic() if is_show_clue else EditorialType.serif(false))
	txt_lbl.add_theme_font_size_override("font_size", CHOICE_FONT_SIZE)
	txt_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI if is_show_clue else COL_BRIGHT_TEXT)
	content_vb.add_child(txt_lbl)

	_choice_rows.append({
		"choice_id": cid,
		"panel": holder,
		"btn": btn,
		"num_lbl": num_lbl,
		"text_lbl": txt_lbl,
		"disabled": false,
		"clue_marked": is_clue_unlocked,
	})


func _add_clue_picker_row(idx: int, item_id: String, title_txt: String, already_shown: bool, is_back: bool = false) -> void:
	var holder := PanelContainer.new()
	holder.name = "RpgCluePickRow_" + item_id
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if already_shown:
		holder.modulate = Color(1.0, 1.0, 1.0, 0.44)
	_choices_vbox.add_child(holder)

	var btn := Button.new()
	btn.name = "RpgCluePickBtn_%d" % (idx + 1)
	btn.flat = true
	btn.disabled = already_shown
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if already_shown else Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, empty)
	var cap_idx := idx
	var cap_id := item_id
	if not already_shown:
		btn.mouse_entered.connect(func():
			_highlighted_choice_idx = cap_idx
			_apply_choice_highlight()
		)
		if is_back:
			btn.pressed.connect(func(): clue_picker_cancelled.emit())
		else:
			btn.pressed.connect(func(): clue_picker_selected.emit(cap_id))
	holder.add_child(btn)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	holder.add_child(pad)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	pad.add_child(row)

	var num_lbl := Label.new()
	num_lbl.text = str(idx + 1)
	num_lbl.custom_minimum_size = Vector2(22, 0)
	num_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num_lbl.add_theme_font_override("font", EditorialType.serif(true))
	num_lbl.add_theme_font_size_override("font_size", 23)
	num_lbl.add_theme_color_override("font_color", Color(MenuStyle.COL_BRASS_HI, 0.55 if already_shown else 1.0))
	row.add_child(num_lbl)

	var txt_lbl := Label.new()
	txt_lbl.text = title_txt
	txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_lbl.add_theme_font_override("font", EditorialType.serif_italic() if is_back else EditorialType.serif(false))
	txt_lbl.add_theme_font_size_override("font_size", CHOICE_FONT_SIZE)
	txt_lbl.add_theme_color_override("font_color", MenuStyle.COL_BRASS_HI if is_back else COL_BRIGHT_TEXT)
	row.add_child(txt_lbl)

	if already_shown:
		var tag := Label.new()
		tag.text = "Shown"
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_font_override("font", EditorialType.sans(false))
		tag.add_theme_font_size_override("font_size", 14)
		tag.add_theme_color_override("font_color", Color(MenuStyle.COL_VELLUM, 0.72))
		row.add_child(tag)

	_choice_rows.append({
		"choice_id": item_id,
		"panel": holder,
		"btn": btn,
		"num_lbl": num_lbl,
		"text_lbl": txt_lbl,
		"disabled": already_shown,
		"is_back": is_back,
	})


func _first_enabled_choice_idx() -> int:
	for i in range(_choice_rows.size()):
		if not bool(_choice_rows[i].get("disabled", false)):
			return i
	return 0


func _apply_choice_highlight() -> void:
	for i in range(_choice_rows.size()):
		var r: Dictionary = _choice_rows[i]
		var panel := r["panel"] as PanelContainer
		var selected := (i == _highlighted_choice_idx) and not bool(r.get("disabled", false))
		var sb := StyleBoxFlat.new()
		if selected:
			sb.bg_color = Color(0.16, 0.125, 0.078, 0.88)
			sb.border_color = COL_CHOICE_HI_BORDER
			sb.border_width_left = 3
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.set_corner_radius_all(4)
		else:
			sb.bg_color = Color(0.05, 0.04, 0.03, 0.25)
			sb.border_color = Color(MenuStyle.COL_BRASS, 0.14)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(4)
		panel.add_theme_stylebox_override("panel", sb)
	call_deferred("_ensure_highlighted_choice_visible")


func step_highlighted_choice(delta_idx: int) -> void:
	if _choice_rows.is_empty():
		return
	var n := _choice_rows.size()
	var nxt := _highlighted_choice_idx
	for _tries in range(n):
		nxt = posmod(nxt + delta_idx, n)
		if not bool(_choice_rows[nxt].get("disabled", false)):
			_highlighted_choice_idx = nxt
			_apply_choice_highlight()
			return


func get_highlighted_choice_id() -> String:
	if _choice_rows.is_empty():
		return ""
	var idx := clampi(_highlighted_choice_idx, 0, _choice_rows.size() - 1)
	if bool(_choice_rows[idx].get("disabled", false)):
		return ""
	return String(_choice_rows[idx]["choice_id"])


func get_choice_id_by_index(idx: int) -> String:
	if idx < 0 or idx >= _choice_rows.size():
		return ""
	if bool(_choice_rows[idx].get("disabled", false)):
		return ""
	return String(_choice_rows[idx]["choice_id"])


func get_choice_index_by_id(choice_id: String) -> int:
	for i in range(_choice_rows.size()):
		if String(_choice_rows[i]["choice_id"]) == choice_id:
			return i
	return -1


func get_choice_row_control(choice_id: String) -> Control:
	var idx := get_choice_index_by_id(choice_id)
	if idx < 0:
		return null
	return _choice_rows[idx]["panel"] as Control


func is_clue_picker_open() -> bool:
	return _dialogue_layer.visible and _clue_picker_mode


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


func _refresh_quality_button_text() -> void:
	if is_instance_valid(_journal_quality_btn):
		_journal_quality_btn.text = "GRAPHICS: %s" % GameState.graphics_quality.to_upper()


func _toggle_graphics_quality() -> void:
	var nxt := "low" if GameState.graphics_quality == "high" else "high"
	GameState.set_graphics_quality(nxt)
	_refresh_quality_button_text()


func _journal_buttons() -> Array[Button]:
	var btns: Array[Button] = []
	if is_instance_valid(_journal_close_btn):
		btns.append(_journal_close_btn)
	if is_instance_valid(_journal_save_quit_btn):
		btns.append(_journal_save_quit_btn)
	if is_instance_valid(_journal_quality_btn):
		btns.append(_journal_quality_btn)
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
	if owner == _journal_quality_btn:
		_toggle_graphics_quality()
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
			var cdef := rpg.get_clue_display_def(cid)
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
# Slow Room-to-Room Transition Curtain (with new room title + date/time)
# ---------------------------------------------------------------------------

func show_room_transition(room_title: String, datetime_text: String) -> void:
	_transition_active = true
	_transition_swapped = false
	_transition_phase = 1
	_transition_timer = 0.0
	_transition_title_lbl.text = room_title
	_transition_date_lbl.text = datetime_text
	_transition_layer.visible = true
	_transition_layer.modulate.a = 0.0
	_journal_open = false
	_journal_layer.visible = false


func is_room_transitioning() -> bool:
	return _transition_active


func get_transition_text() -> String:
	return "%s — %s" % [_transition_title_lbl.text, _transition_date_lbl.text] if _transition_title_lbl else ""


func step_room_transition(dt: float) -> void:
	if not _transition_active:
		return
	const FADE_IN_SEC := 0.55
	const HOLD_SEC := 0.75
	const FADE_OUT_SEC := 0.55
	_transition_timer += dt
	if _transition_phase == 1:
		var t := clampf(_transition_timer / FADE_IN_SEC, 0.0, 1.0)
		_transition_layer.modulate.a = t * t * (3.0 - 2.0 * t)
		if t >= 1.0:
			_transition_layer.modulate.a = 1.0
			if not _transition_swapped:
				_transition_swapped = true
				room_transition_midpoint.emit()
			_transition_phase = 2
			_transition_timer = 0.0
	elif _transition_phase == 2:
		_transition_layer.modulate.a = 1.0
		if _transition_timer >= HOLD_SEC:
			_transition_phase = 3
			_transition_timer = 0.0
	elif _transition_phase == 3:
		var t := clampf(_transition_timer / FADE_OUT_SEC, 0.0, 1.0)
		_transition_layer.modulate.a = 1.0 - (t * t * (3.0 - 2.0 * t))
		if t >= 1.0:
			_finish_room_transition()


func skip_room_transition() -> void:
	if not _transition_active:
		return
	if not _transition_swapped:
		_transition_swapped = true
		room_transition_midpoint.emit()
	_finish_room_transition()


func _finish_room_transition() -> void:
	_transition_active = false
	_transition_phase = 0
	_transition_timer = 0.0
	_transition_layer.visible = false
	_transition_layer.modulate.a = 0.0
	room_transition_finished.emit()


# ---------------------------------------------------------------------------
# End-of-Scene Card
# ---------------------------------------------------------------------------

func show_end_card(text: String = "January 1931, noon") -> void:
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
