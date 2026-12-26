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
const FS_DISPLAY := 40
const FS_HEADER := 20
const FS_BODY := 15
const FS_CAPTION := 12
const FS_MICRO := 10

# --- Spacing ---
const PAD := 20
const GAP := 12
const GAP_SM := 6
const PANEL_ALPHA := 0.92


static func card_style(border_col: Color = COL_BRASS, bg_col: Color = Color(COL_INK, PANEL_ALPHA)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.content_margin_left = PAD + 2
	sb.content_margin_right = PAD + 2
	sb.content_margin_top = PAD
	sb.content_margin_bottom = PAD
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 10
	return sb


static func btn_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


## Bright frame drawn around whichever control the controller has highlighted.
static func focus_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.93, 0.74, 0.10)
	sb.border_color = COL_SNOW
	sb.set_border_width_all(3)
	sb.set_expand_margin_all(3.0)
	return sb


static func style_button(btn: Button, danger: bool = false, accent_cyan: bool = false) -> void:
	var bc := COL_FLARE_HI if danger else (COL_CYAN if accent_cyan else COL_BRASS)
	var bg := Color(0.08, 0.14, 0.16, 0.96) if accent_cyan else Color(0.14, 0.12, 0.09, 0.95)
	btn.add_theme_stylebox_override("normal", btn_style(bg, bc))
	btn.add_theme_stylebox_override("hover", btn_style(bc, COL_BRASS_HI))
	btn.add_theme_stylebox_override("pressed", btn_style(bc.darkened(0.2), COL_BRASS_HI))
	btn.add_theme_stylebox_override("focus", focus_style())
	btn.add_theme_color_override("font_color", COL_FLARE_HI if danger else (COL_CYAN if accent_cyan else COL_SNOW))
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.04))


## A quiet "Leave / Back" button: no fill, dim text, brass only on hover.
static func style_button_subtle(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", btn_style(Color(0, 0, 0, 0), Color(COL_BRASS, 0.25)))
	btn.add_theme_stylebox_override("hover", btn_style(Color(COL_BRASS, 0.14), COL_BRASS))
	btn.add_theme_stylebox_override("pressed", btn_style(Color(COL_BRASS, 0.24), COL_BRASS_HI))
	btn.add_theme_stylebox_override("focus", focus_style())
	btn.add_theme_color_override("font_color", COL_VELLUM_DIM)
	btn.add_theme_color_override("font_hover_color", COL_VELLUM)


## The one main action on a screen: solid brass, dark ink text.
static func style_button_primary(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", btn_style(COL_BRASS, COL_BRASS_HI))
	btn.add_theme_stylebox_override("hover", btn_style(COL_BRASS_HI, COL_VELLUM))
	btn.add_theme_stylebox_override("pressed", btn_style(COL_BRASS.darkened(0.2), COL_BRASS_HI))
	btn.add_theme_stylebox_override("focus", focus_style())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, COL_INK)


## Sets a label to one step of the type scale: "display", "header", "body",
## "caption" or "micro".
static func style_label(lbl: Label, role: String = "body", col: Color = COL_VELLUM) -> void:
	var sizes := {"display": FS_DISPLAY, "header": FS_HEADER, "body": FS_BODY, "caption": FS_CAPTION, "micro": FS_MICRO}
	lbl.add_theme_font_size_override("font_size", int(sizes.get(role, FS_BODY)))
	lbl.add_theme_color_override("font_color", col)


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
static func keycap(key_text: String, col: Color = COL_BRASS_HI) -> PanelContainer:
	var cap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_INK, 0.9)
	sb.border_color = col
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	cap.add_theme_stylebox_override("panel", sb)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl := Label.new()
	lbl.name = "Key"
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	style_label(lbl, "micro", col)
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
