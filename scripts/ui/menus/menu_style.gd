class_name MenuStyle
extends RefCounted
## The one design system for every menu and the HUD: palette, type scale,
## spacing, brass-framed cards, buttons, and small reusable parts (dividers,
## keycap badges, pill tags, hint rows). Screens should build from these
## instead of hand-rolling their own colours and style boxes.

# --- Palette: aged vellum ink on charcoal-walnut, brass hairlines ---
const COL_VELLUM := Color("efe6d2")
const COL_VELLUM_DIM := Color("efe6d2", 0.62)
const COL_INK := Color("100d0a")
const COL_BRASS := Color("c8a252")
const COL_BRASS_HI := Color("e3c98a")
const COL_BRASS_DIM := Color("c8a252", 0.45)
const COL_CRIMSON := Color("b8483e") # urgency only
const COL_VERDIGRIS := Color("7fb8a8") # instrument / signal accent only
# Older names, kept so existing screens keep working.
const COL_SNOW := COL_VELLUM
const COL_FLARE_HI := Color("e0685a")
const COL_CYAN := Color("9bd6d0")
const COL_VIOLET := Color(0.80, 0.58, 1.0)
const COL_BLOOD_BRASS := Color(0.66, 0.22, 0.19)

# --- Type scale ---
const FS_DISPLAY := 46
const FS_TITLE_COMPACT := 38
const FS_HEADER := 22
const FS_BODY := 15
const FS_CAPTION := 13
const FS_MICRO := 12

# --- Spacing ---
const PAD := 20
const GAP := 12
const GAP_SM := 6
const PANEL_ALPHA := 0.92


# --- Internal tones (derived from the palette; screens should not need these) ---
const _WALNUT := Color(0.125, 0.102, 0.078, 0.95) # resting button fill, one step above the panel ink
const _FOCUS_RING := Color("f6e7b8") # brass warmed toward vellum: the controller highlight
const _DISABLED_INK := Color("efe6d2", 0.34)


## A card: charcoal-walnut fill, 1px brass hairline, soft shadow falling
## slightly downward so the card sits above the scene. For the small brass
## corner marks, also call add_corner_ticks() on the panel that wears this.
static func card_style(border_col: Color = COL_BRASS, bg_col: Color = Color(COL_INK, PANEL_ALPHA)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.content_margin_left = PAD + 2
	sb.content_margin_right = PAD + 2
	sb.content_margin_top = PAD
	sb.content_margin_bottom = PAD
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	return sb


## The basic button box: flat fill, 1px border, comfortable padding.
static func btn_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


## The frame drawn around whichever control the controller or keyboard has
## highlighted: a thin warm-brass ring standing just off the control, with a
## faint glow and a slight lift of the fill. Obvious, but not a white box.
static func focus_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = _FOCUS_RING
	sb.set_border_width_all(2)
	sb.set_expand_margin_all(3.0)
	# The glow also washes faintly across the control itself, which is what
	# gives the highlighted button its slight lift.
	sb.shadow_color = Color(COL_BRASS_HI, 0.16)
	sb.shadow_size = 6
	return sb


## Gives any focusable control (tab bar, slider, list...) the same highlight
## ring the buttons use, so the controller highlight looks alike everywhere.
static func style_focus(ctrl: Control) -> void:
	ctrl.add_theme_stylebox_override("focus", focus_style())


## Gives checkboxes the shared caption size, vellum/brass inks, and focus ring.
static func style_checkbox(cb: CheckBox) -> void:
	cb.add_theme_font_size_override("font_size", FS_CAPTION)
	cb.add_theme_color_override("font_color", COL_VELLUM)
	cb.add_theme_color_override("font_hover_color", COL_BRASS_HI)
	cb.add_theme_color_override("font_pressed_color", COL_BRASS_HI)
	cb.add_theme_color_override("font_hover_pressed_color", COL_BRASS_HI)
	cb.add_theme_color_override("font_focus_color", COL_BRASS_HI)
	cb.add_theme_color_override("font_disabled_color", _DISABLED_INK)
	style_focus(cb)


## Shared by the three button looks: sets every state of the box and the text
## so no state is left to Godot's grey defaults.
static func _apply_button(btn: Button, boxes: Dictionary, inks: Dictionary) -> void:
	btn.add_theme_stylebox_override("normal", boxes["normal"])
	btn.add_theme_stylebox_override("hover", boxes["hover"])
	btn.add_theme_stylebox_override("pressed", boxes["pressed"])
	btn.add_theme_stylebox_override("hover_pressed", boxes["pressed"])
	btn.add_theme_stylebox_override("disabled", boxes["disabled"])
	btn.add_theme_stylebox_override("focus", focus_style())
	btn.add_theme_font_override("font", EditorialType.sans(true))
	btn.add_theme_color_override("font_color", inks["normal"])
	btn.add_theme_color_override("font_focus_color", inks["focus"])
	btn.add_theme_color_override("font_hover_color", inks["hover"])
	btn.add_theme_color_override("font_pressed_color", inks["pressed"])
	btn.add_theme_color_override("font_hover_pressed_color", inks["pressed"])
	btn.add_theme_color_override("font_disabled_color", _DISABLED_INK)


## The standard button. Resting: dark walnut with a brass hairline. Hover: the
## fill warms and the frame brightens. Pressed: solid accent with dark ink
## text. Disabled: faded. `danger` gives the crimson variant, `accent_cyan`
## the verdigris "instrument" variant.
static func style_button(btn: Button, danger: bool = false, accent_cyan: bool = false) -> void:
	var accent := COL_BRASS
	var accent_hi := COL_BRASS_HI
	var ink := COL_VELLUM
	var bg := _WALNUT
	if danger:
		accent = COL_CRIMSON
		accent_hi = COL_FLARE_HI
		ink = Color("e8847a") # crimson lifted enough to read on the dark fill
		bg = Color(0.15, 0.078, 0.066, 0.95)
	elif accent_cyan:
		accent = COL_VERDIGRIS
		accent_hi = Color("b4dccf")
		ink = Color("a9d6c8")
		bg = Color(0.075, 0.115, 0.105, 0.95)
	var hover_bg := Color(bg.lerp(accent, 0.24), 0.97)
	_apply_button(btn, {
		"normal": btn_style(bg, Color(accent, 0.85)),
		"hover": btn_style(hover_bg, accent_hi),
		"pressed": btn_style(accent, accent_hi),
		"disabled": btn_style(Color(bg, 0.55), Color(accent, 0.22)),
	}, {
		"normal": ink,
		"focus": ink.lerp(Color.WHITE, 0.35),
		"hover": ink.lerp(Color.WHITE, 0.35),
		"pressed": COL_INK,
	})


## A quiet "Leave / Back" button: no fill, dim text, brass only on hover.
static func style_button_subtle(btn: Button) -> void:
	_apply_button(btn, {
		"normal": btn_style(Color(0, 0, 0, 0), Color(COL_BRASS, 0.25)),
		"hover": btn_style(Color(COL_BRASS, 0.14), COL_BRASS),
		"pressed": btn_style(Color(COL_BRASS, 0.30), COL_BRASS_HI),
		"disabled": btn_style(Color(0, 0, 0, 0), Color(COL_BRASS, 0.12)),
	}, {
		"normal": COL_VELLUM_DIM,
		"focus": COL_VELLUM,
		"hover": COL_VELLUM,
		"pressed": COL_BRASS_HI,
	})


## The one main action on a screen: solid brass, dark ink text.
static func style_button_primary(btn: Button) -> void:
	_apply_button(btn, {
		"normal": btn_style(COL_BRASS, COL_BRASS_HI),
		"hover": btn_style(COL_BRASS_HI, COL_VELLUM),
		"pressed": btn_style(COL_BRASS.darkened(0.22), COL_BRASS),
		"disabled": btn_style(Color(COL_BRASS, 0.16), Color(COL_BRASS, 0.25)),
	}, {
		"normal": COL_INK,
		"focus": COL_INK,
		"hover": COL_INK,
		"pressed": COL_INK,
	})


## Sets a label to one step of the type scale: "display", "header", "body",
## "caption" or "micro". Display and header roles wear bundled EB Garamond;
## readable UI roles wear bundled Inter.
static func style_label(lbl: Label, role: String = "body", col: Color = COL_VELLUM) -> void:
	if role == "display" or role == "header":
		lbl.add_theme_font_override("font", EditorialType.serif(true))
	else:
		lbl.add_theme_font_override("font", EditorialType.sans(false))
	lbl.add_theme_font_size_override("font_size", font_size(role))
	lbl.add_theme_color_override("font_color", col)


## The pixel size of one step of the type scale ("display", "header",
## "body", "caption", "micro"). Unknown names give the body size.
static func font_size(role: String) -> int:
	match role:
		"display": return FS_DISPLAY
		"header": return FS_HEADER
		"caption": return FS_CAPTION
		"micro": return FS_MICRO
	return FS_BODY


## Same as style_label, for a RichTextLabel: sets the size of its normal,
## bold and italic text together, and its default colour.
static func style_rich_text(rtl: RichTextLabel, role: String = "body", col: Color = COL_VELLUM) -> void:
	var px := font_size(role)
	rtl.add_theme_font_override("normal_font", EditorialType.sans(false))
	rtl.add_theme_font_override("bold_font", EditorialType.sans(true))
	rtl.add_theme_font_override("italics_font", EditorialType.serif_italic())
	for key in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		rtl.add_theme_font_size_override(key, px)
	rtl.add_theme_color_override("default_color", col)


## Bundled Inter SemiBold with extra space between letters, for small
## capitalised labels (section headers, tags). `spacing` is in pixels.
static func tracked_font(spacing: int = 2) -> Font:
	return EditorialType.spaced(spacing)


## Scales every Label, Button, CheckBox, and RichTextLabel under `root_node`
## cleanly by `scale_val` (1.0, 1.25, or 1.5), remembering each control's base size.
static func apply_text_scale(root_node: Node, scale_val: float) -> void:
	if root_node == null:
		return
	var s := clampf(scale_val, 1.0, 1.5)
	if root_node is Label or root_node is Button or root_node is TabContainer:
		var ctrl := root_node as Control
		var base_fs: int = int(ctrl.get_meta("_nw_base_fs", 0))
		if base_fs <= 0:
			base_fs = ctrl.get_theme_font_size("font_size")
			if base_fs <= 0:
				base_fs = FS_BODY
			ctrl.set_meta("_nw_base_fs", base_fs)
		ctrl.add_theme_font_size_override("font_size", clampi(roundi(float(base_fs) * s), 12, 68))
	elif root_node is RichTextLabel:
		var rtl := root_node as RichTextLabel
		var base_rfs: int = int(rtl.get_meta("_nw_base_fs", 0))
		if base_rfs <= 0:
			base_rfs = rtl.get_theme_font_size("normal_font_size")
			if base_rfs <= 0:
				base_rfs = FS_BODY
			rtl.set_meta("_nw_base_fs", base_rfs)
		var scaled_rfs := clampi(roundi(float(base_rfs) * s), 12, 48)
		for key in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
			rtl.add_theme_font_size_override(key, scaled_rfs)
	for child in root_node.get_children():
		apply_text_scale(child, s)


## A translucent dark strip for HUD text that must read over snow and shadow.
static func strip_style(alpha: float = 0.72, border_col: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_INK, alpha)
	sb.border_color = border_col
	sb.set_border_width_all(1 if border_col.a > 0.0 else 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


## A 1px brass rule between sections.
static func divider(col: Color = COL_BRASS_DIM) -> Control:
	var rule := ColorRect.new()
	rule.color = col
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


## A small key badge such as E, TAB or 1. Pass the bare key name, no brackets.
## Single letters come out square; wide keys (TAB, SPACE) grow to fit. Pass
## `round_pad` = true for controller buttons (A, B, LB) to get a rounded badge.
static func keycap(key_text: String, col: Color = COL_BRASS_HI, round_pad: bool = false) -> PanelContainer:
	var cap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_INK, 0.92)
	sb.border_color = Color(col, 0.9)
	sb.set_border_width_all(1)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	if round_pad:
		sb.set_corner_radius_all(11)
	else:
		sb.border_width_bottom = 2 # the thicker lower edge reads as a raised key
		sb.set_corner_radius_all(2)
	cap.add_theme_stylebox_override("panel", sb)
	cap.custom_minimum_size = Vector2(22, 0)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl := Label.new()
	lbl.name = "Key"
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label(lbl, "caption", col)
	cap.add_child(lbl)
	return cap


## A small outlined status tag such as SAVED or DEPTH COVER.
static func pill(tag_text: String, col: Color = COL_BRASS) -> PanelContainer:
	var tag := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.12)
	sb.border_color = Color(col, 0.8)
	sb.set_border_width_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	tag.add_theme_stylebox_override("panel", sb)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl := Label.new()
	lbl.name = "Tag"
	lbl.text = tag_text
	style_label(lbl, "micro", col.lightened(0.2)) # text a touch brighter than the frame, for legibility
	lbl.add_theme_font_override("font", tracked_font(1))
	tag.add_child(lbl)
	return tag


## A compact row of control hints: pairs of [key, what it does], for example
## hint_row([["E", "Use"], ["TAB", "Journal"]]).
static func hint_row(pairs: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP_SM)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(pairs.size()):
		var pair: Array = pairs[i]
		row.add_child(keycap(String(pair[0])))
		var lbl := Label.new()
		lbl.text = String(pair[1])
		style_label(lbl, "caption", COL_VELLUM_DIM)
		row.add_child(lbl)
		if i < pairs.size() - 1:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(GAP, 0)
			row.add_child(gap)
	return row



## A section heading: small, letter-spaced brass capitals over a hairline
## rule. Returns a VBoxContainer holding a Label named "Title" and the rule
## (named "Rule"). The text is shown as given, so pass it in capitals.
static func section_header(title_text: String, col: Color = COL_BRASS) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.name = "Title"
	lbl.text = title_text
	style_label(lbl, "caption", col)
	lbl.add_theme_font_override("font", tracked_font(2))
	box.add_child(lbl)
	var rule := divider(Color(col, 0.45))
	rule.name = "Rule"
	box.add_child(rule)
	return box


## Adds four small brass corner marks just inside the frame of a card (any
## panel wearing card_style). Purely decorative: ignores the mouse and takes
## no space. Returns the overlay (named "CornerTicks") in case it must be
## hidden or removed later. Safe to call once per panel.
static func add_corner_ticks(host: Control, col: Color = COL_BRASS, length: float = 10.0, inset: float = 5.0) -> Control:
	var ticks := Control.new()
	ticks.name = "CornerTicks"
	ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(ticks)
	# A container host squeezes its children inside the padding, so the marks
	# are measured from the host's own outer edge, not from this overlay's.
	ticks.draw.connect(func() -> void:
		var r := Rect2(-ticks.position, host.size).grow(-inset)
		if r.size.x < length * 3.0 or r.size.y < length * 3.0:
			return
		for corner in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)],
				[Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
			var at: Vector2 = corner[0]
			var dir: Vector2 = corner[1]
			# Each arm is a 1px-thick filled bar so it stays crisp at any scale.
			ticks.draw_rect(Rect2(at, Vector2(length * dir.x, dir.y)).abs(), col)
			ticks.draw_rect(Rect2(at, Vector2(dir.x, length * dir.y)).abs(), col)
	)
	host.resized.connect(ticks.queue_redraw)
	return ticks
