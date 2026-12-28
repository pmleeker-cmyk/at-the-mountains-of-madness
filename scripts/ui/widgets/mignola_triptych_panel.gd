class_name MignolaTriptychPanel
extends Control
## Three small woodcut panels (I, II, III) that tell a chapter's or an
## ending's story in pictures. Used by the chapter card and the ending page.

# ── MIGNOLA WOODCUT / INK-PANEL TRIPTYCH STORY CARDS (CHAPTERS & ENDINGS) ─────
var story_key: String = "chapter_2"

func set_story(key: String) -> void:
	story_key = key
	queue_redraw()

func _spot_color() -> Color:
	match story_key:
		"chapter_4", "miskatonic_guardian", "dean_of_northwing":
			return Color(0.92, 0.76, 0.42, 0.96)
		"chapter_5", "innsmouth_escape", "innsmouth_bargain":
			return Color(0.42, 0.88, 0.78, 0.96)
		"chapter_6", "dunwich_banished", "dunwich_legacy":
			return Color(0.92, 0.56, 0.34, 0.96)
		"chapter_7", "hyperborea_threshold", "hyperborea_sleeper":
			return Color(0.56, 0.86, 1.0, 0.96)
		"chapter_8", "black_stone_shattered", "black_stone_vision":
			return Color(0.96, 0.44, 0.28, 0.96)
		"chapter_3", "insight":
			return Color(0.78, 0.50, 1.0, 0.96)
		"chapter_2", "sea_true":
			return Color(0.45, 0.94, 0.97, 0.96)
		"escape":
			return Color(0.95, 0.41, 0.33, 0.96)
		"madness":
			return Color(0.88, 0.22, 0.20, 0.96)
		"cold":
			return Color(0.68, 0.84, 0.94, 0.92)
		_:
			return Color(0.86, 0.75, 0.54, 0.94)

func _sky_color() -> Color:
	match story_key:
		"chapter_4", "miskatonic_guardian", "dean_of_northwing":
			return Color(0.11, 0.08, 0.07, 1.0)
		"chapter_5", "innsmouth_escape", "innsmouth_bargain":
			return Color(0.04, 0.13, 0.13, 1.0)
		"chapter_6", "dunwich_banished", "dunwich_legacy":
			return Color(0.14, 0.07, 0.05, 1.0)
		"chapter_7", "hyperborea_threshold", "hyperborea_sleeper":
			return Color(0.06, 0.10, 0.17, 1.0)
		"chapter_8", "black_stone_shattered", "black_stone_vision":
			return Color(0.15, 0.05, 0.09, 1.0)
		"chapter_3", "insight":
			return Color(0.11, 0.06, 0.18, 1.0)
		"chapter_2", "sea_true":
			return Color(0.05, 0.12, 0.15, 1.0)
		"escape", "madness":
			return Color(0.14, 0.06, 0.06, 1.0)
		"cold":
			return Color(0.10, 0.14, 0.18, 1.0)
		_:
			return Color(0.09, 0.10, 0.13, 1.0)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 16.0 or h <= 16.0:
		return
	var gutter := 10.0
	var pw := floorf((w - gutter * 2.0) / 3.0) # whole pixels keep the hairline frames crisp
	var spot := _spot_color()
	var sky := _sky_color()
	var ink := Color(0.03, 0.03, 0.04, 1.0)
	var vellum := Color(MenuStyle.COL_VELLUM, 0.92)
	var brass := MenuStyle.COL_BRASS
	var font := ThemeDB.fallback_font
	var romans: Array[String] = ["I", "II", "III"]

	for i in range(3):
		var px := float(i) * (pw + gutter)
		var prect := Rect2(Vector2(px, 0.0), Vector2(pw, h))
		# Heavy woodcut ink backing & sky wash
		draw_rect(prect, ink, true)
		var inner := Rect2(Vector2(px + 3.0, 3.0), Vector2(pw - 6.0, h - 6.0))
		draw_rect(inner, sky, true)

		# Upper chiaroscuro raking woodcut hatch lines
		for k in range(8):
			var hy := 8.0 + float(k) * 7.5
			var alpha := 0.24 - float(k) * 0.022
			draw_line(Vector2(inner.position.x + 4.0, hy), Vector2(inner.end.x - 4.0, hy + 4.0), Color(spot.r, spot.g, spot.b, maxf(0.04, alpha)), 1.1)

		_draw_panel_art(i, inner, spot, ink, vellum)

		# Heavy graphic-novel double panel border & Roman numeral corner plaque
		draw_rect(prect, brass, false, 1.0)
		draw_rect(inner, Color(0.02, 0.02, 0.03, 0.95), false, 1.4)
		var plaque := Rect2(Vector2(px + 6.0, 6.0), Vector2(20.0, 16.0))
		draw_rect(plaque, ink, true)
		draw_rect(plaque, brass, false, 1.0)
		if font:
			draw_string(font, Vector2(px + 10.0, 18.0), romans[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, vellum)

func _draw_panel_art(panel_idx: int, r: Rect2, spot: Color, ink: Color, vellum: Color) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var pw := r.size.x
	var ph := r.size.y
	var cx := x0 + pw * 0.5
	var by := y0 + ph

	if panel_idx == 0:
		# Panel I: Architectural / Polar Threshold Silhouette
		if story_key in ["chapter_3", "insight"]:
			# Ascending broken cyclopean sky-stair & violet moon/star disc
			draw_circle(Vector2(x0 + pw * 0.72, y0 + ph * 0.30), 14.0, Color(spot.r, spot.g, spot.b, 0.30))
			draw_arc(Vector2(x0 + pw * 0.72, y0 + ph * 0.30), 14.0, 0.0, TAU, 24, spot, 1.8)
			for s in range(5):
				var sx := x0 + 10.0 + float(s) * (pw * 0.16)
				var sh := 22.0 + float(s) * 16.0
				draw_rect(Rect2(Vector2(sx, by - sh), Vector2(pw * 0.18, sh)), ink, true)
				draw_line(Vector2(sx, by - sh), Vector2(sx + pw * 0.18, by - sh), spot, 1.5)
			# Lone Dyer silhouette climbing top step
			var dx := x0 + pw * 0.64
			var dy := by - 76.0
			draw_rect(Rect2(Vector2(dx - 4.0, dy - 16.0), Vector2(8.0, 16.0)), ink, true)
			draw_circle(Vector2(dx, dy - 20.0), 4.2, ink)
			draw_circle(Vector2(dx + 4.0, dy - 19.0), 2.2, vellum)
		elif story_key in ["chapter_2", "sea_true"]:
			# Five-Pointed Basalt Valve unsealing with cyan light spilling through
			draw_circle(Vector2(cx, y0 + ph * 0.54), 34.0, Color(spot.r, spot.g, spot.b, 0.22))
			draw_arc(Vector2(cx, y0 + ph * 0.54), 32.0, 0.0, TAU, 32, spot, 2.4)
			draw_arc(Vector2(cx, y0 + ph * 0.54), 21.0, 0.0, TAU, 28, vellum, 1.5)
			var star_pts := PackedVector2Array()
			var outer := PackedVector2Array()
			for i in range(5):
				var a := -PI * 0.5 + float(i) * TAU / 5.0
				outer.append(Vector2(cx, y0 + ph * 0.54) + Vector2(cos(a), sin(a)) * 26.0)
			for i in range(6):
				star_pts.append(outer[(i * 2) % 5])
			draw_polyline(star_pts, spot, 2.0, true)
			draw_rect(Rect2(Vector2(x0, by - 18.0), Vector2(pw, 18.0)), ink, true)
		else:
			# Jagged Antarctic peaks & wrecked 1931 ski-plane tail fin in snowdrift
			var mtn := PackedVector2Array([
				Vector2(x0, by - 30.0),
				Vector2(x0 + pw * 0.26, y0 + 26.0),
				Vector2(x0 + pw * 0.52, by - 46.0),
				Vector2(x0 + pw * 0.80, y0 + 18.0),
				Vector2(x0 + pw, by - 34.0),
				Vector2(x0 + pw, by),
				Vector2(x0, by),
			])
			draw_colored_polygon(mtn, ink)
			# Wrecked ski-plane angled fuselage & crimson wing stripe
			draw_line(Vector2(x0 + 18.0, by - 18.0), Vector2(x0 + pw * 0.62, by - 36.0), vellum, 5.0)
			draw_line(Vector2(x0 + 24.0, by - 20.0), Vector2(x0 + pw * 0.46, by - 29.0), spot, 2.4)
			draw_line(Vector2(x0 + 20.0, by - 18.0), Vector2(x0 + 14.0, by - 34.0), vellum, 3.5)

	elif panel_idx == 1:
		# Panel II: Central Confrontation / Discovery Focal Point
		if story_key in ["chapter_3", "insight"]:
			# Bipyramidal Astral Survey Pylon struck by forked violet lightning
			var bolt := PackedVector2Array([
				Vector2(cx + 12.0, y0 + 4.0),
				Vector2(cx - 6.0, y0 + 34.0),
				Vector2(cx + 8.0, y0 + 48.0),
				Vector2(cx, y0 + 78.0),
			])
			draw_polyline(bolt, Color(spot.r, spot.g, spot.b, 0.45), 6.0, true)
			draw_polyline(bolt, vellum, 2.2, true)
			var pylon := PackedVector2Array([
				Vector2(cx - 16.0, by),
				Vector2(cx - 8.0, by - 54.0),
				Vector2(cx, by - 72.0),
				Vector2(cx + 8.0, by - 54.0),
				Vector2(cx + 16.0, by),
			])
			draw_colored_polygon(pylon, ink)
			draw_circle(Vector2(cx, by - 58.0), 8.5, spot)
			draw_circle(Vector2(cx, by - 58.0), 4.0, vellum)
		elif story_key in ["chapter_2", "sea_true"]:
			# Blazing Cyan Elder Beacon reflected on the subterranean sea
			draw_rect(Rect2(Vector2(x0, by - 26.0), Vector2(pw, 26.0)), ink, true)
			for w_i in range(4):
				var wy := by - 20.0 + float(w_i) * 5.0
				draw_line(Vector2(cx - 26.0 + float(w_i) * 4.0, wy), Vector2(cx + 26.0 - float(w_i) * 4.0, wy), spot, 1.4)
			var obelisk := PackedVector2Array([
				Vector2(cx - 14.0, by - 24.0),
				Vector2(cx - 6.0, y0 + 34.0),
				Vector2(cx, y0 + 20.0),
				Vector2(cx + 6.0, y0 + 34.0),
				Vector2(cx + 14.0, by - 24.0),
			])
			draw_colored_polygon(obelisk, ink)
			draw_circle(Vector2(cx, y0 + 34.0), 16.0, Color(spot.r, spot.g, spot.b, 0.28))
			draw_circle(Vector2(cx, y0 + 34.0), 6.5, vellum)
		elif story_key == "madness":
			# Hypnotic five-pointed crimson eye mandala
			draw_circle(Vector2(cx, y0 + ph * 0.50), 34.0, ink)
			draw_arc(Vector2(cx, y0 + ph * 0.50), 34.0, 0.0, TAU, 32, spot, 2.5)
			draw_arc(Vector2(cx, y0 + ph * 0.50), 20.0, 0.0, TAU, 24, vellum, 1.6)
			draw_circle(Vector2(cx, y0 + ph * 0.50), 8.0, spot)
			draw_line(Vector2(cx, y0 + ph * 0.50 - 15.0), Vector2(cx, y0 + ph * 0.50 + 15.0), ink, 3.2)
		elif story_key == "cold":
			# Half-buried storm lantern flickering out in driving katabatic snow
			draw_rect(Rect2(Vector2(x0, by - 28.0), Vector2(pw, 28.0)), ink, true)
			draw_rect(Rect2(Vector2(cx - 9.0, by - 46.0), Vector2(18.0, 22.0)), ink, true)
			draw_rect(Rect2(Vector2(cx - 9.0, by - 46.0), Vector2(18.0, 22.0)), spot, false, 1.6)
			draw_circle(Vector2(cx, by - 35.0), 4.0, vellum)
			for g in range(7):
				var gy := y0 + 18.0 + float(g) * 14.0
				draw_line(Vector2(x0 + 8.0, gy), Vector2(x0 + pw - 8.0, gy + 10.0), Color(0.86, 0.93, 0.98, 0.42), 1.4)
		else:
			# Solo Prof. Dyer silhouette holding blazing flare & raking headlamp cone
			draw_rect(Rect2(Vector2(x0, by - 18.0), Vector2(pw, 18.0)), ink, true)
			var beam := PackedVector2Array([
				Vector2(cx - 8.0, by - 54.0),
				Vector2(x0 + pw - 4.0, y0 + 24.0),
				Vector2(x0 + pw - 4.0, by - 20.0),
			])
			draw_colored_polygon(beam, Color(0.95, 0.90, 0.74, 0.22))
			draw_rect(Rect2(Vector2(cx - 14.0, by - 50.0), Vector2(14.0, 32.0)), ink, true)
			draw_circle(Vector2(cx - 7.0, by - 56.0), 6.5, ink)
			# Raised flare hand
			draw_line(Vector2(cx - 2.0, by - 44.0), Vector2(cx + 14.0, by - 62.0), ink, 4.0)
			draw_circle(Vector2(cx + 16.0, by - 64.0), 11.0, Color(spot.r, spot.g, spot.b, 0.36))
			draw_circle(Vector2(cx + 16.0, by - 64.0), 4.2, vellum)

	else:
		# Panel III: Cosmic Scale / Monster Reveal
		if story_key in ["chapter_3", "insight"]:
			# Colossal Black Range Beyond the Mountains & Five-Pointed Astral Mirage Sigil
			var sc := Vector2(cx, y0 + 23.0)
			var outer2 := PackedVector2Array()
			var spts := PackedVector2Array()
			for i in range(5):
				var a := -PI * 0.5 + float(i) * TAU / 5.0
				outer2.append(sc + Vector2(cos(a), sin(a)) * 14.5)
			for i in range(6):
				spts.append(outer2[(i * 2) % 5])
			draw_polyline(spts, spot, 2.0, true)
			var spires := PackedVector2Array([
				Vector2(x0, by),
				Vector2(x0, by - 40.0),
				Vector2(x0 + pw * 0.22, y0 + 38.0),
				Vector2(x0 + pw * 0.40, by - 44.0),
				Vector2(cx, y0 + 42.0),
				Vector2(x0 + pw * 0.66, by - 42.0),
				Vector2(x0 + pw * 0.84, y0 + 34.0),
				Vector2(x0 + pw, by - 36.0),
				Vector2(x0 + pw, by),
			])
			draw_colored_polygon(spires, ink)
		elif story_key == "sea_true":
			# Winged Elder Thing soaring above five-sided basalt towers
			draw_rect(Rect2(Vector2(x0 + 12.0, by - 58.0), Vector2(22.0, 58.0)), ink, true)
			draw_rect(Rect2(Vector2(x0 + pw - 36.0, by - 72.0), Vector2(24.0, 72.0)), ink, true)
			var ec := Vector2(cx, y0 + 48.0)
			draw_line(ec, ec + Vector2(-34.0, -16.0), ink, 5.0)
			draw_line(ec, ec + Vector2(34.0, -16.0), ink, 5.0)
			draw_line(ec, ec + Vector2(-28.0, 6.0), spot, 1.8)
			draw_line(ec, ec + Vector2(28.0, 6.0), spot, 1.8)
			draw_circle(ec, 8.0, ink)
			draw_circle(ec + Vector2(0.0, -10.0), 4.5, spot)
		elif story_key in ["chapter_1", "cold"]:
			# Colossal dead five-sided Elder City monoliths silhouetted against polar night
			var widths: Array[float] = [20.0, 26.0, 22.0, 28.0]
			var heights: Array[float] = [58.0, 92.0, 72.0, 84.0]
			for t_i in range(4):
				var tx := x0 + 10.0 + float(t_i) * (pw * 0.23)
				var tw: float = widths[t_i]
				var th: float = heights[t_i]
				draw_rect(Rect2(Vector2(tx, by - th), Vector2(tw, th)), ink, true)
				draw_line(Vector2(tx, by - th), Vector2(tx + tw, by - th), spot, 1.4)
		else:
			# Towering black Shoggoth protoplasm wall studded with glowing crimson eyes
			draw_circle(Vector2(cx + 8.0, by - 40.0), 44.0, ink)
			draw_circle(Vector2(cx - 18.0, by - 26.0), 32.0, ink)
			draw_circle(Vector2(cx + 26.0, by - 24.0), 30.0, ink)
			var eyes: Array[Vector2] = [
				Vector2(cx - 12.0, by - 36.0),
				Vector2(cx + 4.0, by - 54.0),
				Vector2(cx + 20.0, by - 42.0),
				Vector2(cx - 2.0, by - 28.0),
				Vector2(cx + 16.0, by - 22.0),
				Vector2(cx - 22.0, by - 18.0),
			]
			for ep in eyes:
				draw_circle(ep, 4.4, Color(0.95, 0.22, 0.16, 0.95))
				draw_circle(ep, 1.8, vellum)
