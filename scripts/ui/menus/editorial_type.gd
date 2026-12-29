class_name EditorialType
extends RefCounted
## Bundled 1931 typography helpers shared across titles, menus, chapter cards,
## endings, and the HUD: EB Garamond (SIL OFL) for display/editorial serif
## headings and Inter (SIL OFL) for crisp, readable interface copy.
## Zero reliance on player-installed system fonts.

const SERIF_REG_PATH := "res://assets/fonts/EBGaramond12-Regular.otf"
const SERIF_ITALIC_PATH := "res://assets/fonts/EBGaramond12-Italic.otf"
const SANS_REG_PATH := "res://assets/fonts/Inter-Regular.otf"
const SANS_SEMIBOLD_PATH := "res://assets/fonts/Inter-SemiBold.otf"
const SANS_BOLD_PATH := "res://assets/fonts/Inter-Bold.otf"

static var _serif_cache: Dictionary = {}
static var _sans_cache: Dictionary = {}
static var _spaced_cache: Dictionary = {}
static var _italic_font: Font


static func _load_font_file(path: String) -> FontFile:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is FontFile:
			return res as FontFile
	return null


## Bundled Inter sans-serif for crisp HUD and menu readability.
static func sans(bold: bool = false) -> Font:
	if _sans_cache.has(bold):
		return _sans_cache[bold]
	var base := _load_font_file(SANS_SEMIBOLD_PATH if bold else SANS_REG_PATH)
	if base == null:
		base = _load_font_file(SANS_REG_PATH)
	if base != null:
		_sans_cache[bold] = base
		return base
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["Inter", "DejaVu Sans", "sans-serif"])
	fallback.font_weight = 600 if bold else 400
	_sans_cache[bold] = fallback
	return fallback


## Bundled 1931 EB Garamond serif for mastheads, chapter cards, and section headers.
## Uses EB Garamond Regular with subtle embolden for bold weights and Inter fallback
## so symbols (em-dashes, arrows, middle dots) never drop out.
static func serif(bold: bool = true) -> Font:
	if _serif_cache.has(bold):
		return _serif_cache[bold]
	var base := _load_font_file(SERIF_REG_PATH)
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		if bold:
			fv.variation_embolden = 0.28
		var fb := _load_font_file(SANS_SEMIBOLD_PATH if bold else SANS_REG_PATH)
		if fb != null:
			fv.fallbacks = [fb]
		_serif_cache[bold] = fv
		return fv
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["EB Garamond", "Georgia", "Liberation Serif", "serif"])
	fallback.font_weight = 700 if bold else 400
	_serif_cache[bold] = fallback
	return fallback


## Bundled EB Garamond italic for literary epigraphs and handwritten excerpts.
static func serif_italic() -> Font:
	if _italic_font != null:
		return _italic_font
	var base := _load_font_file(SERIF_ITALIC_PATH)
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		var fb := _load_font_file(SANS_REG_PATH)
		if fb != null:
			fv.fallbacks = [fb]
		_italic_font = fv
		return fv
	return serif(false)


## Bundled Inter SemiBold with extra letter spacing for small-capital lines.
static func spaced(extra_px: int = 2) -> Font:
	if _spaced_cache.has(extra_px):
		return _spaced_cache[extra_px]
	var f := FontVariation.new()
	var base := _load_font_file(SANS_SEMIBOLD_PATH)
	if base != null:
		f.base_font = base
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
