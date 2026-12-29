class_name ApparatusKit
extends RefCounted
## Shared "expedition instrument case" parts for the four apparatus screens:
## the shortwave radio, the star lock, the apparatus puzzles and the mural
## rubbing. Each of them builds the same card from here (name and one-line
## objective at the top, the instrument in a dark brass-rimmed well, one status
## line, then a row of control hints) so they read as one family of
## instruments. Colours, type sizes and spacing all come from MenuStyle.

const CARD_W := 680.0
const OVERLAY_COL := Color(0.025, 0.022, 0.02, 0.86)
const CASE_BG := Color(0.09, 0.08, 0.07, 0.98)
const WELL_BG := Color(0.035, 0.033, 0.032, 1.0)
## Raised parts inside a well: ring faces, slider tracks, gauge backs.
const PLATE_BG := Color(0.085, 0.08, 0.074, 1.0)
## Live signal, a matched setting, a decoded seal.
const COL_SIGNAL := MenuStyle.COL_VERDIGRIS
## Strain and danger only: wrong attempts, forcing the lock.
const COL_STRAIN := Color("cf5a4e")
const BTN_FONT := 13


## Builds the dimmed backdrop and the instrument card on `host`, and returns the
## parts a screen needs to keep hold of:
##   overlay, card, style, head, sub, back, body, status, hints, actions, whisper
static func build_case(host: Control, title: String, subtitle: String) -> Dictionary:
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = OVERLAY_COL
	overlay.visible = false
	host.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, 0)
	var style := MenuStyle.card_style(MenuStyle.COL_BRASS, CASE_BG)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", MenuStyle.GAP)
	card.add_child(vb)

	# Four brass screw heads in the corners of the case.
	var screws := Control.new()
	screws.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screws.draw.connect(func() -> void: _draw_screws(screws, style))
	card.add_child(screws)

	# Name plate: instrument name, one-line objective, and the way out.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", MenuStyle.GAP)
	vb.add_child(top)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	top.add_child(names)
	var head := Label.new()
	head.text = title
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	MenuStyle.style_label(head, "header", MenuStyle.COL_BRASS_HI)
	names.add_child(head)
	var sub := Label.new()
	sub.text = subtitle
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_label(sub, "caption", MenuStyle.COL_VELLUM_DIM)
	names.add_child(sub)
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", MenuStyle.FS_CAPTION)
	MenuStyle.style_button_subtle(back)
	top.add_child(back)

	vb.add_child(MenuStyle.divider())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", MenuStyle.GAP)
	vb.add_child(body)

	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(0, 22)
	MenuStyle.style_label(status, "body", MenuStyle.COL_VELLUM)
	vb.add_child(status)

	vb.add_child(MenuStyle.divider())

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", MenuStyle.GAP)
	foot.custom_minimum_size = Vector2(0, 30)
	vb.add_child(foot)
	var hints := HBoxContainer.new()
	hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hints.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(hints)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(actions)

	var whisper := Label.new()
	whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MenuStyle.style_label(whisper, "caption", Color(COL_STRAIN, 0.85))
	whisper.visible = false
	vb.add_child(whisper)

	return {
		"overlay": overlay, "card": card, "style": style, "head": head, "sub": sub,
		"back": back, "body": body, "status": status, "hints": hints,
		"actions": actions, "whisper": whisper,
	}


## Scales an instrument case card cleanly for 100% / 125% / 150% UI text
## while clamping width inside smaller viewports such as 1280x720.
static func apply_responsive_scale(card: PanelContainer) -> void:
	if card == null:
		return
	var vp := card.get_viewport_rect().size
	if vp.x <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := clampf(GameState.ui_text_scale, 1.0, 1.5)
	card.custom_minimum_size.x = minf(maxf(480.0, vp.x - 48.0), CARD_W * (1.0 + (s - 1.0) * 0.36))
	MenuStyle.apply_text_scale(card, s)


static func _draw_screws(on: Control, style: StyleBoxFlat) -> void:
	var inset := 10.0
	var mx := style.content_margin_left - inset
	var my := style.content_margin_top - inset
	for p in [Vector2(-mx, -my), Vector2(on.size.x + mx, -my), Vector2(-mx, on.size.y + my), Vector2(on.size.x + mx, on.size.y + my)]:
		on.draw_circle(p, 3.0, Color(MenuStyle.COL_BRASS, 0.55))
		on.draw_line(p + Vector2(-1.8, -1.8), p + Vector2(1.8, 1.8), Color(MenuStyle.COL_INK, 0.9), 1.0, true)


## The dark recessed panel an instrument sits in, with a brass bezel.
static func well() -> PanelContainer:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = WELL_BG
	sb.border_color = Color(MenuStyle.COL_BRASS, 0.8)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(5)
	frame.add_theme_stylebox_override("panel", sb)
	return frame


## A small button for the footer. `kind` is "primary" (the one main action),
## "danger" or "plain".
static func action_button(kind: String = "plain") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", BTN_FONT)
	match kind:
		"primary":
			MenuStyle.style_button_primary(b)
		"danger":
			MenuStyle.style_button(b, true)
		_:
			MenuStyle.style_button(b)
	return b


## Gives a gauge bar the shared look: dark back, thin brass rim, coloured fill.
static func style_meter(bar: ProgressBar, fill_col: Color = COL_SIGNAL) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = WELL_BG
	bg.border_color = MenuStyle.COL_BRASS_DIM
	bg.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.border_color = Color(0, 0, 0, 0)
	fill.set_border_width_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A tiny engraved caption such as SIGNAL or CHARCOAL CLARITY.
static func engraved(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	MenuStyle.style_label(lbl, "micro", MenuStyle.COL_BRASS)
	return lbl


## Fills the footer's hint row. Each entry is [key, what it does], optionally
## followed by what a mouse click on the key badge should do: one Callable, or
## two when the badge names a pair of keys (left half, right half).
static func set_hints(holder: HBoxContainer, specs: Array) -> void:
	for c in holder.get_children():
		holder.remove_child(c)
		c.free()
	var pairs: Array = []
	for spec in specs:
		pairs.append([spec[0], spec[1]])
	var row := MenuStyle.hint_row(pairs)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	holder.add_child(row)
	var caps: Array = []
	_collect_keycaps(row, caps)
	for i in range(mini(caps.size(), specs.size())):
		var spec: Array = specs[i]
		if spec.size() >= 3:
			_make_clickable(caps[i], spec[2], spec[3] if spec.size() >= 4 else Callable())


static func _collect_keycaps(node: Node, into: Array) -> void:
	for c in node.get_children():
		if c is Control and c.has_node("Key"):
			into.append(c)
		else:
			_collect_keycaps(c, into)


static func _make_clickable(cap: Control, on_first: Callable, on_second: Callable) -> void:
	cap.mouse_filter = Control.MOUSE_FILTER_STOP
	cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if on_second.is_valid() and ev.position.x > cap.size.x * 0.5:
				on_second.call()
			elif on_first.is_valid():
				on_first.call()
			cap.accept_event())


# --- Drawing helpers shared by the custom-drawn instruments ---

## The dark floor of a well. `shock` (0..1) flushes it red after a wrong attempt.
static func draw_well_floor(on: CanvasItem, area: Vector2, shock: float = 0.0) -> void:
	var bg := WELL_BG.lerp(Color(0.24, 0.06, 0.05, 1.0), clampf(shock, 0.0, 1.0))
	on.draw_rect(Rect2(Vector2.ZERO, area), bg, true)


## Thin brass brackets in the four corners of a well.
static func draw_corner_brackets(on: CanvasItem, area: Vector2, col: Color = MenuStyle.COL_BRASS_DIM) -> void:
	var inset := 6.0
	var arm := 14.0
	for xs in [0.0, 1.0]:
		for ys in [0.0, 1.0]:
			var p := Vector2(inset if xs < 0.5 else area.x - inset, inset if ys < 0.5 else area.y - inset)
			var dx := arm if xs < 0.5 else -arm
			var dy := arm if ys < 0.5 else -arm
			on.draw_line(p, p + Vector2(dx, 0.0), col, 1.5)
			on.draw_line(p, p + Vector2(0.0, dy), col, 1.5)


## Text drawn inside an instrument, clipped to `max_w` so it can never run out
## of its box. `align` is one of the HORIZONTAL_ALIGNMENT_* values.
static func draw_text(on: CanvasItem, pos: Vector2, text: String, font_size: int, col: Color, max_w: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeDB.fallback_font
	if font:
		on.draw_string(font, pos, text, align, max_w, font_size, col)
