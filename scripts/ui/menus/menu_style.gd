class_name MenuStyle
extends RefCounted
## Shared colours and brass-frame styles for every menu.

const COL_SNOW := Color(0.91, 0.89, 0.82)
const COL_BRASS := Color(0.72, 0.58, 0.34)
const COL_BRASS_HI := Color(0.86, 0.75, 0.54)
const COL_FLARE_HI := Color(0.95, 0.41, 0.33)
const COL_CYAN := Color(0.61, 0.90, 0.93)
const COL_VIOLET := Color(0.80, 0.58, 1.0)
const COL_BLOOD_BRASS := Color(0.66, 0.22, 0.19)


static func card_style(border_col: Color = COL_BRASS, bg_col: Color = Color(0.08, 0.075, 0.065, 0.97)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb


static func btn_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 2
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
