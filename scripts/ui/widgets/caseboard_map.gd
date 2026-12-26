class_name CaseboardMap
extends Control
## The parchment map at the head of the Journal's Caseboard.
##
## A plan of the three campus rooms in the order their doors join them, a pin for every lead
## that belongs to a room, a marker for the room the Professor is standing in, and crimson
## twine from a room to the place its lead points at: from the Study to Antarctica once Lake's
## telegram has been read, and from the Orne Library to Special Collections once the call slip
## has been found. It only reads GameState; it changes nothing.

const PAPER := Color(0.80, 0.72, 0.56)
const PAPER_EDGE := Color(0.55, 0.44, 0.29)
const INK := Color(0.19, 0.13, 0.09)
const INK_FAINT := Color(0.19, 0.13, 0.09, 0.45)
const TWINE := Color(0.63, 0.10, 0.09)
const SEA := Color(0.52, 0.60, 0.56, 0.55)
const PIN_CLOSED := Color(0.16, 0.36, 0.30)
const PIN_IN_HAND := Color(0.72, 0.52, 0.16)

const ROOM_TITLES: Dictionary = {"lounge": "FACULTY LOUNGE", "library": "ORNE LIBRARY", "study": "THE STUDY"}
## The words in a lead's "room" line that place it in a room.
const ROOM_WORDS: Dictionary = {"lounge": "Lounge", "library": "Library", "study": "Study"}

## Rooms from left to right, as their doors join them.
var _rooms: Array[String] = []
## The room the Professor is in, or "" away from the campus.
var _current: String = ""
## Places the twine runs to: "antarctica", "special_collections".
var _routes: Array[String] = []
## Room -> the status of each lead pinned there ("CLOSED", "IN HAND", "OPEN").
var _pins: Dictionary = {}


func _init() -> void:
	name = "CaseboardMap"
	custom_minimum_size = Vector2(480.0, 184.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Read the investigation as it stands and redraw.
func refresh() -> void:
	_rooms.assign(GameState.CAMPUS_ROOM_ORDER)
	_current = GameState.campus_room if GameState.chapter == 0 else ""
	_routes.clear()
	if GameState.has_campus_clue("telegram_read"):
		_routes.append("antarctica")
	if GameState.has_campus_clue("call_slip"):
		_routes.append("special_collections")
	_pins.clear()
	for room: String in _rooms:
		var statuses: Array[String] = []
		_pins[room] = statuses
	for lead: Dictionary in GameState.get_campus_caseboard():
		var where: String = String(lead.get("room", ""))
		for room: String in _rooms:
			if where.contains(String(ROOM_WORDS[room])):
				var list: Array[String] = _pins[room]
				list.append(String(lead.get("status", "OPEN")))
	queue_redraw()


## What the map is showing (for tests and screen readers).
func get_map_state() -> Dictionary:
	return {"rooms": _rooms.duplicate(), "current": _current, "routes": _routes.duplicate(), "pins": _pins.duplicate(true)}


## One line describing the map, read out with the rest of the Caseboard.
func describe() -> String:
	var parts: Array[String] = []
	if _current != "":
		parts.append("You are in %s." % String(ROOM_TITLES.get(_current, _current)).capitalize())
	if _routes.has("antarctica"):
		parts.append("Twine runs from the Study to Antarctica.")
	if _routes.has("special_collections"):
		parts.append("Twine runs from the Orne Library to Special Collections.")
	return "MAP   " + (" ".join(parts) if not parts.is_empty() else "No lead is pinned yet.")


static func _hash(a: float, b: float) -> float:
	var v: float = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


## Where each room is drawn, for a map of this size.
func _room_rects(area: Rect2) -> Dictionary:
	var out: Dictionary = {}
	var n: int = maxi(1, _rooms.size())
	var gap: float = 16.0
	var plan_w: float = area.size.x * 0.62
	var rw: float = (plan_w - gap * float(n - 1)) / float(n)
	var rh: float = area.size.y * 0.36
	var y: float = area.position.y + area.size.y * 0.42
	for i in range(_rooms.size()):
		out[_rooms[i]] = Rect2(area.position.x + 14.0 + float(i) * (rw + gap), y, rw, rh)
	return out


func _twine(from: Vector2, to: Vector2) -> void:
	var pts := PackedVector2Array()
	var sag: float = minf(22.0, from.distance_to(to) * 0.10)
	for i in range(21):
		var t: float = float(i) / 20.0
		pts.append(from.lerp(to, t) + Vector2(0.0, sin(t * PI) * sag))
	draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.25), 3.5, true)
	draw_polyline(pts, TWINE, 2.0, true)
	for p: Vector2 in [from, to]:
		draw_circle(p, 4.0, TWINE.darkened(0.35))
		draw_circle(p + Vector2(-1.0, -1.0), 2.0, TWINE.lightened(0.35))


func _text(pos: Vector2, text: String, font_size: int, col: Color, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(get_theme_default_font(), pos, text, align, width, font_size, col)


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	# the sheet: aged paper, darker at the edge, foxed
	draw_rect(full, PAPER_EDGE)
	draw_rect(Rect2(0.5, 0.5, size.x - 1.0, size.y - 1.0), MenuStyle.COL_BRASS, false, 1.0)
	draw_rect(full.grow(-3.0), PAPER)
	for i in range(46):
		var fp := Vector2(_hash(float(i), 1.0) * size.x, _hash(float(i), 2.0) * size.y)
		draw_circle(fp, 2.0 + _hash(float(i), 3.0) * 7.0, Color(0.50, 0.36, 0.20, 0.05 + 0.06 * _hash(float(i), 4.0)))
	draw_rect(full.grow(-7.0), INK_FAINT, false, 1.0)
	var area := full.grow(-10.0)
	_text(area.position + Vector2(8.0, 16.0), "MISKATONIC UNIVERSITY  ·  ARKHAM, MASS.  ·  AUTUMN TERM 1931", 12, INK)

	var rects: Dictionary = _room_rects(area)

	# the Miskatonic, running below the college
	var river := PackedVector2Array()
	var plan_right: float = area.position.x + area.size.x * 0.64
	var ry: float = area.end.y - 12.0
	for i in range(41):
		var t: float = float(i) / 40.0
		river.append(Vector2(lerpf(area.position.x + 6.0, plan_right, t), ry + sin(t * 9.0) * 3.0))
	draw_polyline(river, SEA, 5.0, true)
	draw_polyline(river, INK_FAINT, 1.0, true)
	_text(Vector2(area.position.x + 16.0, ry - 5.0), "Miskatonic R.", 10, INK_FAINT)

	# Special Collections: the caged stacks behind the Library
	var cage := Rect2()
	if rects.has("library"):
		var lib: Rect2 = rects["library"]
		cage = Rect2(lib.position.x + lib.size.x * 0.52, lib.position.y - 30.0, lib.size.x * 0.44, 22.0)
		draw_rect(cage, Color(PAPER.darkened(0.10), 1.0))
		var bars: int = 7
		for b in range(bars + 1):
			var bx: float = cage.position.x + cage.size.x * float(b) / float(bars)
			draw_line(Vector2(bx, cage.position.y), Vector2(bx, cage.end.y), INK_FAINT, 1.0)
		draw_rect(cage, INK, false, 1.5)
		draw_line(Vector2(cage.get_center().x, cage.end.y), Vector2(cage.get_center().x, lib.position.y), INK, 1.5)
		_text(Vector2(cage.position.x - 60.0, cage.position.y - 4.0), "SPECIAL COLLECTIONS", 10, INK, cage.size.x + 120.0, HORIZONTAL_ALIGNMENT_CENTER)

	# the three rooms and the doors between them
	for i in range(_rooms.size()):
		var room: String = _rooms[i]
		var r: Rect2 = rects[room]
		var here: bool = room == _current
		draw_rect(r, Color(PAPER.lightened(0.10) if here else PAPER.darkened(0.04), 1.0))
		draw_rect(r, INK, false, 2.5 if here else 1.5)
		_text(Vector2(r.position.x, r.position.y + 15.0), String(ROOM_TITLES.get(room, room.to_upper())), 11, INK, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if i + 1 < _rooms.size():
			var nr: Rect2 = rects[_rooms[i + 1]]
			var dy: float = r.get_center().y + 6.0
			draw_line(Vector2(r.end.x, dy - 3.0), Vector2(nr.position.x, dy - 3.0), INK, 1.5)
			draw_line(Vector2(r.end.x, dy + 3.0), Vector2(nr.position.x, dy + 3.0), INK, 1.5)
		# a pin for each lead that belongs here
		var statuses: Array[String] = []
		statuses.assign(_pins.get(room, []))
		for k in range(statuses.size()):
			var pp := Vector2(r.position.x + 14.0 + float(k) * 13.0, r.end.y - 11.0)
			if statuses[k] == "CLOSED":
				draw_circle(pp, 4.0, PIN_CLOSED)
			elif statuses[k] == "IN HAND":
				draw_circle(pp, 4.0, PIN_IN_HAND)
				draw_arc(pp, 4.0, 0.0, TAU, 14, INK, 1.0)
			else:
				draw_arc(pp, 3.5, 0.0, TAU, 14, INK, 1.2)
		if here:
			var mk := Vector2(r.get_center().x, r.position.y + 30.0)
			draw_colored_polygon(PackedVector2Array([mk + Vector2(0.0, 7.0), mk + Vector2(-5.0, -3.0), mk + Vector2(5.0, -3.0)]), TWINE)
			draw_circle(mk + Vector2(0.0, -4.0), 5.0, TWINE)
			draw_circle(mk + Vector2(0.0, -4.0), 2.0, PAPER)

	# inset: Antarctica, with Lake's camp marked
	var inset := Rect2(area.position.x + area.size.x * 0.70, area.position.y + 24.0, area.size.x * 0.28, area.size.y - 34.0)
	var pole: Vector2 = inset.get_center() + Vector2(0.0, 2.0)
	var rad: float = minf(inset.size.x, inset.size.y) * 0.46
	draw_circle(pole, rad, SEA)
	draw_arc(pole, rad, 0.0, TAU, 48, INK_FAINT, 1.0)
	draw_arc(pole, rad * 0.55, 0.0, TAU, 40, INK_FAINT, 1.0)
	for m in range(6):
		var ma: float = TAU * float(m) / 6.0
		draw_line(pole, pole + Vector2(cos(ma), sin(ma)) * rad, Color(INK_FAINT, 0.22), 1.0)
	var coast := PackedVector2Array()
	for i in range(72):
		var a: float = TAU * float(i) / 72.0
		var cr: float = 0.60 + 0.08 * sin(a * 2.0 + 0.6) + 0.05 * sin(a * 5.0 + 1.9) + 0.14 * maxf(0.0, cos(a - 0.35))
		# the Ross Sea and the Weddell Sea bite into the coast
		cr -= 0.16 * exp(-pow(angle_difference(a, 1.75) / 0.22, 2.0)) + 0.14 * exp(-pow(angle_difference(a, -1.95) / 0.25, 2.0))
		coast.append(pole + Vector2(cos(a), sin(a)) * cr * rad)
	draw_colored_polygon(coast, Color(PAPER.lightened(0.16), 1.0))
	coast.append(coast[0])
	draw_polyline(coast, INK, 1.3, true)
	var camp: Vector2 = pole + Vector2(cos(1.45), sin(1.45)) * rad * 0.30
	draw_line(camp + Vector2(-4.0, -4.0), camp + Vector2(4.0, 4.0), INK, 1.5)
	draw_line(camp + Vector2(-4.0, 4.0), camp + Vector2(4.0, -4.0), INK, 1.5)
	_text(Vector2(inset.position.x, inset.position.y - 2.0), "ANTARCTICA", 11, INK, inset.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(camp + Vector2(12.0, -10.0), "Lake's camp", 10, INK)

	# crimson twine, last, so it lies over everything
	if _routes.has("antarctica") and rects.has("study"):
		var st: Rect2 = rects["study"]
		_twine(Vector2(st.end.x - 12.0, st.position.y + 26.0), camp)
	if _routes.has("special_collections") and rects.has("library"):
		var lb: Rect2 = rects["library"]
		_twine(Vector2(lb.position.x + lb.size.x * 0.20, lb.position.y), cage.get_center())
