class_name EditorialType
extends RefCounted
## Two small lettering helpers shared by the chapter card and the ending
## front page: a serif face for mastheads and headlines, and widely spaced
## capitals for datelines and section labels.

static var _serif_cache: Dictionary = {}
static var _spaced_cache: Dictionary = {}


## A bookish serif from whatever the computer has installed. If none of the
## named faces exist the game's normal font is used, so text always shows.
static func serif(bold: bool = true) -> Font:
	if _serif_cache.has(bold):
		return _serif_cache[bold]
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Libre Baskerville", "Baskerville", "Georgia", "Times New Roman",
		"Liberation Serif", "Noto Serif", "DejaVu Serif", "serif",
	])
	f.font_weight = 700 if bold else 400
	f.allow_system_fallback = true
	_serif_cache[bold] = f
	return f


## The normal font with extra room between letters, for small-capital lines.
static func spaced(extra_px: int = 2) -> Font:
	if _spaced_cache.has(extra_px):
		return _spaced_cache[extra_px]
	var f := FontVariation.new()
	f.spacing_glyph = extra_px
	_spaced_cache[extra_px] = f
	return f


## Styles a label as a line of spaced small capitals (the text itself is not
## changed, only how it is drawn).
static func small_caps(lbl: Label, role: String = "caption", col: Color = MenuStyle.COL_BRASS, extra_px: int = 2) -> void:
	MenuStyle.style_label(lbl, role, col)
	lbl.add_theme_font_override("font", spaced(extra_px))
	lbl.uppercase = true


## A short centred brass rule of a fixed width.
static func short_rule(width: float, col: Color = MenuStyle.COL_BRASS_DIM) -> Control:
	var rule := ColorRect.new()
	rule.color = col
	rule.custom_minimum_size = Vector2(width, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule
