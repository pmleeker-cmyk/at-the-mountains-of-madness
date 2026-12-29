class_name CaseboardMapCanvas
extends Control
## Procedural 1931 Miskatonic Investigation Corkboard with pinned expedition cards
## and live red-string connections reacting to discovered clues and archived clears.

signal node_selected(node_id: String)

var _nodes: Array[Dictionary] = []
var _strings: Array[Dictionary] = []
var _selected_id: String = "antarctica"
var _ant_cleared: bool = false
var _twine_reveal: float = 1.0
var _twine_tween: Tween


func select_node(nid: String) -> void:
	_selected_id = nid
	GameState.pulse_haptics(0.08, 0.04, 0.03)
	node_selected.emit(nid)
	queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(0, 248)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	# The board can be highlighted with the keyboard or a controller; left and
	# right then move the choice from card to card.
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Moves the choice to the next (+1) or previous (-1) pinned card.
func step_selection(direction: int) -> void:
	if _nodes.is_empty():
		return
	var idx := 0
	for i in range(_nodes.size()):
		if String(_nodes[i]["id"]) == _selected_id:
			idx = i
	select_node(String(_nodes[posmod(idx + direction, _nodes.size())]["id"]))


func refresh_from_state() -> void:
	var arch: Dictionary = GameState.load_archive()
	var endings: Array = arch.get("endings", [])
	var wt_read: int = GameState.weird_tales_read.size()

	var ant_clear := endings.has("escape") or endings.has("sea_true") or endings.has("insight")
	_ant_cleared = ant_clear
	var misk_clear := endings.has("miskatonic_guardian")
	var inn_clear := endings.has("innsmouth_escape") or endings.has("innsmouth_bargain")
	var dun_clear := endings.has("dunwich_banished") or endings.has("dunwich_legacy")
	var hyp_clear := endings.has("hyperborea_threshold") or endings.has("hyperborea_sleeper")
	var str_clear := endings.has("black_stone_shattered") or endings.has("black_stone_vision")

	var inn_clue := GameState.has_campus_clue("innsmouth_lead") or GameState.has_campus_clue("innsmouth_ledger") or inn_clear
	var dun_clue := GameState.has_campus_clue("dunwich_lead") or GameState.has_campus_clue("necronomicon_notes") or dun_clear
	var hyp_clue := wt_read >= 1 or GameState.has_campus_clue("eibon_marginalia") or hyp_clear
	var str_clue := wt_read >= 1 or GameState.has_campus_clue("von_junzt_notes") or str_clear

	# Order puts Antarctica first so keyboard/gamepad left-right stepping starts at Chapter I
	_nodes = [
		{
			"id": "antarctica",
			"title": "ANTARCTICA",
			"sub": "Ch. I–III · Lovecraft",
			"pos": Vector2(0.18, 0.76),
			"state": "cleared" if ant_clear else "active",
			"badge": "CLEARED" if ant_clear else "START HERE",
			"note": "Lake's Camp, the Subterranean Sea & the Violet Rim beyond the polar peaks.",
		},
		{
			"id": "miskatonic",
			"title": "MISKATONIC",
			"sub": "Arkham · Ch. 0 & IV",
			"pos": Vector2(0.50, 0.52),
			"state": "cleared" if misk_clear else "active",
			"badge": "CLEARED" if misk_clear else ("" if ant_clear else "LATER"),
			"note": "Northwing Study, Orne Library & Faculty Lounge — hub of the 1931 investigation.",
		},
		{
			"id": "dunwich",
			"title": "DUNWICH",
			"sub": "Ch. VI · Lovecraft",
			"pos": Vector2(0.20, 0.24),
			"state": "cleared" if dun_clear else ("active" if dun_clue else "unexplored"),
			"badge": "CLEARED" if dun_clear else ("" if ant_clear else "LATER"),
			"note": "Whateley Farmhouse, Cold Spring Glen & Sentinel Hill Stone Altar.",
		},
		{
			"id": "stregoicavar",
			"title": "STREGOICAVAR",
			"sub": "Ch. VIII · R. E. Howard",
			"pos": Vector2(0.50, 0.16),
			"state": "cleared" if str_clear else ("active" if str_clue else "unexplored"),
			"badge": "CLEARED" if str_clear else ("" if ant_clear else "LATER"),
			"note": "Hungarian Watch-Fire Ridge & the octagonal Black Stone before midnight.",
		},
		{
			"id": "innsmouth",
			"title": "INNSMOUTH",
			"sub": "Ch. V · Lovecraft",
			"pos": Vector2(0.80, 0.24),
			"state": "cleared" if inn_clear else ("active" if inn_clue else "unexplored"),
			"badge": "CLEARED" if inn_clear else ("" if ant_clear else "LATER"),
			"note": "Gilman House, Old Zadok Allen's Wharf & Devil's Reef at high tide.",
		},
		{
			"id": "hyperborea",
			"title": "COMMORIOM",
			"sub": "Ch. VII · C. A. Smith",
			"pos": Vector2(0.82, 0.76),
			"state": "cleared" if hyp_clear else ("active" if hyp_clue else "unexplored"),
			"badge": "CLEARED" if hyp_clear else ("" if ant_clear else "LATER"),
			"note": "Glacial Rim of Commoriom & Eibon's Threshold beneath Mount Voormithadreth.",
		},
	]

	_strings = []
	for n in _nodes:
		var nid := String(n["id"])
		if nid == "miskatonic":
			continue
		if String(n["state"]) != "unexplored":
			_strings.append({"from": "miskatonic", "to": nid, "gold": String(n["state"]) == "cleared"})
	if (ant_clear or inn_clear or dun_clear) and hyp_clear and str_clear:
		_strings.append({"from": "antarctica", "to": "hyperborea", "gold": true})
		_strings.append({"from": "hyperborea", "to": "stregoicavar", "gold": true})
		_strings.append({"from": "stregoicavar", "to": "antarctica", "gold": true})
	if is_inside_tree() and is_visible_in_tree() and not _strings.is_empty():
		if _twine_tween and _twine_tween.is_valid():
			_twine_tween.kill()
		_twine_reveal = 0.0
		_twine_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_twine_tween.tween_method(func(v: float):
			_twine_reveal = v
			queue_redraw()
		, 0.0, 1.0, 0.44).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_twine_reveal = 1.0
	queue_redraw()


func get_map_summary() -> Dictionary:
	var cleared := 0
	for n in _nodes:
		if String(n["state"]) == "cleared":
			cleared += 1
	return {
		"node_count": _nodes.size(),
		"string_count": _strings.size(),
		"cleared_count": cleared,
		"selected_id": _selected_id,
	}


func _node_screen_pos(nid: String, rect: Rect2) -> Vector2:
	for n in _nodes:
		if String(n["id"]) == nid:
			var p: Vector2 = n["pos"]
			return Vector2(rect.position.x + p.x * rect.size.x, rect.position.y + p.y * rect.size.y)
	return rect.get_center()


## Thickness of the walnut frame around the cork.
const FRAME := 9.0
## Height of the caption strip along the bottom of the board.
const CAPTION_H := 30.0
## Size of one pinned index card.
const CARD := Vector2(150.0, 46.0)


## The cork area the cards are pinned to: inside the frame, above the caption strip.
func _board_rect() -> Rect2:
	var inset := FRAME + 6.0
	return Rect2(inset + CARD.x * 0.5 - 20.0, inset, size.x - 2.0 * (inset + CARD.x * 0.5 - 20.0), size.y - 2.0 * inset - CAPTION_H)


func _card_rect(nid: String) -> Rect2:
	var p := _node_screen_pos(nid, _board_rect())
	return Rect2(p - CARD * 0.5, CARD)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		AudioEngine.play_sfx("paper")
		step_selection(-1 if event.is_action_pressed("ui_left", true) else 1)
		accept_event()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = (event as InputEventMouseButton).position
		for n in _nodes:
			# a little slack around the card, so a near miss still counts
			if _card_rect(String(n["id"])).grow(6.0).has_point(mpos):
				AudioEngine.play_sfx("paper")
				select_node(String(n["id"]))
				return


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return
	var font: Font = get_theme_default_font()

	# Walnut frame with a brass hairline outside and a shadow line where it meets the cork
	draw_rect(Rect2(0, 0, w, h), Color(0.16, 0.10, 0.06), true)
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), MenuStyle.COL_BRASS, false, 1.0)
	var cork := Rect2(FRAME, FRAME, w - FRAME * 2.0, h - FRAME * 2.0)
	draw_rect(cork, Color(0.36, 0.25, 0.15), true)
	# Cork grain: small darker and lighter flecks, always in the same places
	for i in range(150):
		var fx := cork.position.x + fposmod(sin(float(i) * 127.1) * 43758.5453, 1.0) * cork.size.x
		var fy := cork.position.y + fposmod(sin(float(i) * 311.7) * 24634.6345, 1.0) * cork.size.y
		var dark := i % 3 != 0
		draw_circle(Vector2(fx, fy), 1.0 + float(i % 4) * 0.6, Color(0.20, 0.13, 0.07, 0.28) if dark else Color(0.55, 0.40, 0.24, 0.20))
	draw_rect(cork, Color(0.05, 0.03, 0.02, 0.75), false, 2.0)
	draw_rect(cork.grow(-2.0), Color(MenuStyle.COL_BRASS, 0.35), false, 1.0)

	if has_focus():
		draw_rect(Rect2(1.5, 1.5, w - 3.0, h - 3.0), MenuStyle.COL_VELLUM, false, 3.0)

	var board_rect := _board_rect()

	# Red string between linked places (gold once a place is cleared), animated smoothly on reveal
	for s_idx in range(_strings.size()):
		var s: Dictionary = _strings[s_idx]
		var p0 := _node_screen_pos(String(s["from"]), board_rect)
		var p1 := _node_screen_pos(String(s["to"]), board_rect)
		# strings run from pin to pin, and the pins sit at the top of each card
		p0.y -= CARD.y * 0.5 - 4.0
		p1.y -= CARD.y * 0.5 - 4.0
		var stagger := float(s_idx) * 0.08
		var seg_t := clampf((_twine_reveal - stagger) / maxf(0.18, 1.0 - stagger), 0.0, 1.0)
		if seg_t <= 0.001:
			continue
		var p_end := p0.lerp(p1, seg_t)
		var is_gold := bool(s.get("gold", false))
		var col := Color(0.90, 0.72, 0.30, 0.95) if is_gold else Color(0.80, 0.16, 0.14, 0.95)
		draw_line(p0 + Vector2(1.5, 2.5), p_end + Vector2(1.5, 2.5), Color(0.05, 0.03, 0.02, 0.5), 3.0, true)
		draw_line(p0, p_end, col, 2.0, true)

	# Pinned index cards
	var selected_title := ""
	var selected_note := ""
	for n in _nodes:
		var nid := String(n["id"])
		var st := String(n["state"])
		var badge := String(n.get("badge", ""))
		var is_sel := nid == _selected_id
		if is_sel:
			var status_tag := badge if badge != "" else st.to_upper()
			selected_title = "%s  ·  %s" % [String(n["title"]), status_tag]
			selected_note = String(n["note"])
		var cr := _card_rect(nid)
		var known := st != "unexplored"
		# Shadow, then aged paper (a duller scrap for places not yet heard of)
		draw_rect(Rect2(cr.position + Vector2(2, 3), cr.size), Color(0.04, 0.02, 0.01, 0.55), true)
		draw_rect(cr, Color(0.90, 0.85, 0.74) if known else Color(0.68, 0.61, 0.50), true)
		if is_sel:
			draw_rect(cr.grow(3.0), MenuStyle.COL_BRASS_HI, false, 2.0)
		draw_rect(cr, Color(0.20, 0.14, 0.09, 0.9), false, 1.0)
		# Ruled line under the title, as on an index card
		draw_line(Vector2(cr.position.x + 8.0, cr.position.y + 26.0), Vector2(cr.end.x - 8.0, cr.position.y + 26.0), Color(0.55, 0.20, 0.16, 0.45 if known else 0.2), 1.0)

		var ink := Color(0.10, 0.07, 0.05) if known else Color(0.13, 0.09, 0.06, 0.92)
		draw_string(font, Vector2(cr.position.x + 8.0, cr.position.y + 21.0), String(n["title"]), HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 16.0, 13, ink)
		draw_string(font, Vector2(cr.position.x + 8.0, cr.position.y + 39.0), String(n["sub"]), HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 16.0, 10, Color(ink, 0.8))

		# Pinned guidance badge (START HERE / LATER / CLEARED) on top-right corner of the card
		if badge != "":
			var bw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0
			var br := Rect2(cr.end.x - bw - 3.0, cr.position.y - 8.0, bw, 15.0)
			var bg_col := MenuStyle.COL_BRASS_HI if badge == "START HERE" else (MenuStyle.COL_VERDIGRIS if badge == "CLEARED" else Color(0.13, 0.10, 0.08, 0.94))
			var fg_col := Color(0.08, 0.06, 0.04) if badge == "START HERE" else (Color(0.96, 0.96, 0.92) if badge == "CLEARED" else Color(0.84, 0.78, 0.66))
			draw_rect(br, bg_col, true)
			draw_rect(br, Color(MenuStyle.COL_BRASS, 0.65), false, 1.0)
			draw_string(font, Vector2(br.position.x + 5.0, br.position.y + 11.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, fg_col)

		# Pushpin at the top centre: gold when cleared, red when live, grey when unknown
		var pin := Vector2(cr.get_center().x, cr.position.y + 4.0)
		var pin_col := Color(0.92, 0.74, 0.26) if st == "cleared" else (Color(0.84, 0.17, 0.15) if st == "active" else Color(0.50, 0.46, 0.40))
		draw_circle(pin + Vector2(1.0, 1.5), 5.5, Color(0.04, 0.02, 0.01, 0.6))
		draw_circle(pin, 5.0, pin_col.darkened(0.35))
		draw_circle(pin, 3.8, pin_col)
		draw_circle(pin + Vector2(-1.2, -1.2), 1.3, Color(1, 1, 1, 0.55))

	# Caption strip: which card is chosen, and what is there
	var strip := Rect2(cork.position.x, cork.end.y - CAPTION_H, cork.size.x, CAPTION_H)
	draw_rect(strip, Color(MenuStyle.COL_INK, 0.92), true)
	draw_line(strip.position, Vector2(strip.end.x, strip.position.y), Color(MenuStyle.COL_BRASS, 0.6), 1.0)
	var title_w := font.get_string_size(selected_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, Vector2(strip.position.x + 12.0, strip.position.y + 20.0), selected_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MenuStyle.COL_BRASS_HI)
	var note_x := strip.position.x + 12.0 + title_w + 16.0
	draw_string(font, Vector2(note_x, strip.position.y + 20.0), selected_note, HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, strip.end.x - 12.0 - note_x), 12, MenuStyle.COL_VELLUM)
