class_name CaseboardMapCanvas
extends Control
## Procedural 1931 Miskatonic Investigation Corkboard with pinned expedition cards
## and live red-string connections reacting to discovered clues and archived clears.

signal node_selected(node_id: String)

var _nodes: Array[Dictionary] = []
var _strings: Array[Dictionary] = []
var _selected_id: String = "miskatonic"


func select_node(nid: String) -> void:
	_selected_id = nid
	node_selected.emit(nid)
	queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(0, 215)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func refresh_from_state() -> void:
	var arch: Dictionary = GameState.load_archive()
	var endings: Array = arch.get("endings", [])
	var wt_read: int = GameState.weird_tales_read.size()

	var ant_clear := endings.has("escape") or endings.has("sea_true") or endings.has("insight")
	var misk_clear := endings.has("miskatonic_guardian")
	var inn_clear := endings.has("innsmouth_escape") or endings.has("innsmouth_bargain")
	var dun_clear := endings.has("dunwich_banished") or endings.has("dunwich_legacy")
	var hyp_clear := endings.has("hyperborea_threshold") or endings.has("hyperborea_sleeper")
	var str_clear := endings.has("black_stone_shattered") or endings.has("black_stone_vision")

	var inn_clue := GameState.has_campus_clue("innsmouth_lead") or GameState.has_campus_clue("innsmouth_ledger") or inn_clear
	var dun_clue := GameState.has_campus_clue("dunwich_lead") or GameState.has_campus_clue("necronomicon_notes") or dun_clear
	var hyp_clue := wt_read >= 1 or GameState.has_campus_clue("eibon_marginalia") or hyp_clear
	var str_clue := wt_read >= 1 or GameState.has_campus_clue("von_junzt_notes") or str_clear

	_nodes = [
		{
			"id": "miskatonic",
			"title": "MISKATONIC",
			"sub": "Arkham · Ch. 0 & IV",
			"pos": Vector2(0.50, 0.52),
			"state": "cleared" if misk_clear else "active",
			"note": "Northwing Study, Orne Library & Faculty Lounge — hub of the 1931 investigation.",
		},
		{
			"id": "antarctica",
			"title": "ANTARCTICA",
			"sub": "Ch. I–III · Lovecraft",
			"pos": Vector2(0.18, 0.76),
			"state": "cleared" if ant_clear else "active",
			"note": "Lake's Camp, the Subterranean Sea & the Violet Rim beyond the polar peaks.",
		},
		{
			"id": "dunwich",
			"title": "DUNWICH",
			"sub": "Ch. VI · Lovecraft",
			"pos": Vector2(0.20, 0.24),
			"state": "cleared" if dun_clear else ("active" if dun_clue else "unexplored"),
			"note": "Whateley Farmhouse, Cold Spring Glen & Sentinel Hill Stone Altar.",
		},
		{
			"id": "innsmouth",
			"title": "INNSMOUTH",
			"sub": "Ch. V · Lovecraft",
			"pos": Vector2(0.80, 0.24),
			"state": "cleared" if inn_clear else ("active" if inn_clue else "unexplored"),
			"note": "Gilman House, Old Zadok Allen's Wharf & Devil's Reef at high tide.",
		},
		{
			"id": "hyperborea",
			"title": "COMMORIOM",
			"sub": "Ch. VII · C. A. Smith",
			"pos": Vector2(0.82, 0.76),
			"state": "cleared" if hyp_clear else ("active" if hyp_clue else "unexplored"),
			"note": "Glacial Rim of Commoriom & Eibon's Threshold beneath Mount Voormithadreth.",
		},
		{
			"id": "stregoicavar",
			"title": "STREGOICAVAR",
			"sub": "Ch. VIII · R. E. Howard",
			"pos": Vector2(0.50, 0.16),
			"state": "cleared" if str_clear else ("active" if str_clue else "unexplored"),
			"note": "Hungarian Watch-Fire Ridge & the octagonal Black Stone before midnight.",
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


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = (event as InputEventMouseButton).position
		var board_rect := Rect2(8, 8, size.x - 16, size.y - 36)
		for n in _nodes:
			var p := _node_screen_pos(String(n["id"]), board_rect)
			if mpos.distance_to(p) <= 58.0:
				AudioEngine.play_sfx("paper")
				select_node(String(n["id"]))
				return


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return

	# Corkboard wooden frame and warm cork backdrop
	draw_rect(Rect2(0, 0, w, h), Color(0.11, 0.08, 0.05, 0.98), true)
	draw_rect(Rect2(4, 4, w - 8, h - 8), Color(0.20, 0.14, 0.09, 0.96), true)
	draw_rect(Rect2(4, 4, w - 8, h - 8), Color(0.58, 0.44, 0.24, 0.72), false, 1.5)

	# Subtle corkboard latitude/longitude threads
	for gx in range(1, 6):
		var lx := w * float(gx) / 6.0
		draw_line(Vector2(lx, 6), Vector2(lx, h - 28), Color(0.42, 0.31, 0.19, 0.16), 1.0)
	for gy in range(1, 4):
		var ly := (h - 28.0) * float(gy) / 4.0
		draw_line(Vector2(6, ly), Vector2(w - 6, ly), Color(0.42, 0.31, 0.19, 0.16), 1.0)

	var board_rect := Rect2(8, 8, w - 16, h - 36)

	# Draw red-string & golden-triumvirate connections
	for s in _strings:
		var p0 := _node_screen_pos(String(s["from"]), board_rect)
		var p1 := _node_screen_pos(String(s["to"]), board_rect)
		var is_gold := bool(s.get("gold", false))
		var col := Color(0.88, 0.70, 0.28, 0.88) if is_gold else Color(0.78, 0.18, 0.16, 0.85)
		draw_line(p0 + Vector2(1.5, 2.0), p1 + Vector2(1.5, 2.0), Color(0.05, 0.03, 0.02, 0.48), 2.5, true)
		draw_line(p0, p1, col, 2.0, true)

	# Draw pinned index cards
	var font: Font = ThemeDB.fallback_font
	var selected_note := ""
	for n in _nodes:
		var nid := String(n["id"])
		var p := _node_screen_pos(nid, board_rect)
		var st := String(n["state"])
		var is_sel := nid == _selected_id
		if is_sel:
			selected_note = "%s (%s) — %s" % [String(n["title"]), st.to_upper(), String(n["note"])]

		var card_w := 126.0
		var card_h := 38.0
		var cr := Rect2(p.x - card_w * 0.5, p.y - card_h * 0.5, card_w, card_h)
		# Card shadow & aged parchment fill
		draw_rect(Rect2(cr.position + Vector2(2, 3), cr.size), Color(0.04, 0.02, 0.01, 0.55), true)
		var bg := Color(0.88, 0.83, 0.72, 0.96) if st != "unexplored" else Color(0.42, 0.36, 0.29, 0.82)
		draw_rect(cr, bg, true)
		var border := Color(0.88, 0.70, 0.28, 1.0) if (is_sel or st == "cleared") else Color(0.28, 0.20, 0.12, 0.9)
		draw_rect(cr, border, false, 2.0 if is_sel else 1.2)

		# Pushpin at top center of card
		var pin_col := Color(0.90, 0.72, 0.24) if st == "cleared" else (Color(0.82, 0.18, 0.16) if st == "active" else Color(0.48, 0.44, 0.38))
		draw_circle(Vector2(p.x, cr.position.y + 3.0), 4.5, Color(0.08, 0.05, 0.03))
		draw_circle(Vector2(p.x, cr.position.y + 3.0), 3.4, pin_col)

		# Title & subtitle
		var ink := Color(0.12, 0.09, 0.06) if st != "unexplored" else Color(0.82, 0.78, 0.70)
		draw_string(font, Vector2(cr.position.x + 6.0, cr.position.y + 20.0), String(n["title"]), HORIZONTAL_ALIGNMENT_LEFT, card_w - 12.0, 11, ink)
		draw_string(font, Vector2(cr.position.x + 6.0, cr.position.y + 32.0), String(n["sub"]), HORIZONTAL_ALIGNMENT_LEFT, card_w - 12.0, 9, Color(ink.r, ink.g, ink.b, 0.76))

	# Bottom dossier strip
	draw_rect(Rect2(4, h - 24, w - 8, 20), Color(0.09, 0.07, 0.05, 0.92), true)
	draw_string(font, Vector2(12, h - 10), selected_note, HORIZONTAL_ALIGNMENT_LEFT, w - 24.0, 10, Color(0.92, 0.85, 0.68))
