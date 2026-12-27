class_name PhotoPlateArt
extends Control
## Drawn widget used by the menus (scripts/ui/menus/).

# ── 1931 SILVER-GELATIN PHOTOGRAPHIC PLATE RENDERER (JOURNAL GALLERY) ─────────
var motif: String = "mural"
var plate_id: String = ""

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 8.0 or h <= 8.0:
		return
	var ink := Color(0.04, 0.045, 0.055, 1.0)
	var silver_hi := Color(0.93, 0.95, 0.98, 0.96)
	var silver_mid := Color(0.56, 0.61, 0.68, 0.85)
	var cx := w * 0.5
	var cy := h * 0.52

	# Dark gelatin plate base + magnesium flash radial falloff
	draw_rect(Rect2(Vector2.ZERO, size), ink, true)
	draw_circle(Vector2(cx, cy), minf(w, h) * 0.46, Color(0.24, 0.27, 0.32, 0.45))
	draw_circle(Vector2(cx, cy), minf(w, h) * 0.30, Color(0.42, 0.46, 0.52, 0.32))

	match motif:
		"shoggoth":
			draw_circle(Vector2(cx, cy + 8.0), 25.0, ink)
			draw_circle(Vector2(cx - 16.0, cy + 14.0), 17.0, ink)
			draw_circle(Vector2(cx + 18.0, cy + 12.0), 18.0, ink)
			for ep in [Vector2(cx - 9, cy + 2), Vector2(cx + 5, cy - 6), Vector2(cx + 14, cy + 6), Vector2(cx - 2, cy + 12), Vector2(cx - 18, cy + 11)]:
				draw_circle(ep, 3.2, Color(0.96, 0.34, 0.28, 0.95))
				draw_circle(ep, 1.4, silver_hi)
		"elder":
			draw_line(Vector2(cx, cy + 2.0), Vector2(cx - 32.0, cy - 14.0), silver_hi, 2.6)
			draw_line(Vector2(cx, cy + 2.0), Vector2(cx + 32.0, cy - 14.0), silver_hi, 2.6)
			draw_line(Vector2(cx, cy + 4.0), Vector2(cx - 26.0, cy + 4.0), silver_mid, 1.8)
			draw_line(Vector2(cx, cy + 4.0), Vector2(cx + 26.0, cy + 4.0), silver_mid, 1.8)
			draw_rect(Rect2(Vector2(cx - 6.0, cy - 8.0), Vector2(12.0, 26.0)), ink, true)
			draw_rect(Rect2(Vector2(cx - 6.0, cy - 8.0), Vector2(12.0, 26.0)), silver_hi, false, 1.4)
			draw_circle(Vector2(cx, cy - 13.0), 4.5, Color(0.65, 0.94, 0.98, 0.95))
		"clash":
			draw_circle(Vector2(cx + 18.0, cy + 10.0), 19.0, ink)
			draw_circle(Vector2(cx + 14.0, cy + 4.0), 2.8, Color(0.96, 0.34, 0.28, 0.95))
			draw_circle(Vector2(cx + 23.0, cy + 10.0), 2.6, Color(0.96, 0.34, 0.28, 0.95))
			draw_line(Vector2(cx - 16.0, cy - 2.0), Vector2(cx - 38.0, cy - 16.0), silver_hi, 2.5)
			draw_line(Vector2(cx - 16.0, cy - 2.0), Vector2(cx + 4.0, cy - 14.0), silver_hi, 2.5)
			draw_circle(Vector2(cx - 16.0, cy - 2.0), 6.5, silver_mid)
			draw_line(Vector2(cx - 6.0, cy + 2.0), Vector2(cx + 8.0, cy + 6.0), silver_hi, 2.2)
		"rim":
			var peaks := PackedVector2Array([
				Vector2(6.0, h - 6.0),
				Vector2(26.0, 24.0),
				Vector2(48.0, h - 22.0),
				Vector2(cx + 4.0, 14.0),
				Vector2(w - 28.0, h - 24.0),
				Vector2(w - 14.0, 22.0),
				Vector2(w - 6.0, h - 6.0),
			])
			draw_polyline(peaks, silver_hi, 2.0, true)
			draw_line(Vector2(cx + 16.0, 8.0), Vector2(cx + 4.0, 32.0), Color(0.84, 0.62, 1.0, 0.96), 2.2)
			draw_circle(Vector2(cx - 18.0, h - 22.0), 5.0, Color(0.84, 0.62, 1.0, 0.95))
		"plane":
			draw_line(Vector2(18.0, h - 18.0), Vector2(w - 22.0, 28.0), silver_hi, 4.2)
			draw_line(Vector2(34.0, 30.0), Vector2(w - 30.0, h - 24.0), silver_mid, 2.6)
			draw_line(Vector2(18.0, h - 18.0), Vector2(14.0, h - 34.0), silver_hi, 3.0)
		"gate":
			draw_arc(Vector2(cx, cy), 24.0, 0.0, TAU, 28, silver_hi, 2.2)
			draw_arc(Vector2(cx, cy), 15.0, 0.0, TAU, 24, silver_mid, 1.5)
			var g_out := PackedVector2Array()
			var g_pts := PackedVector2Array()
			for i in range(5):
				var a := -PI * 0.5 + float(i) * TAU / 5.0
				g_out.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * 14.0)
			for i in range(6):
				g_pts.append(g_out[(i * 2) % 5])
			draw_polyline(g_pts, silver_hi, 1.6, true)
		"beacon":
			var ob := PackedVector2Array([
				Vector2(cx - 10.0, h - 10.0),
				Vector2(cx - 4.0, 20.0),
				Vector2(cx, 12.0),
				Vector2(cx + 4.0, 20.0),
				Vector2(cx + 10.0, h - 10.0),
			])
			draw_polyline(ob, silver_hi, 2.0, true)
			draw_circle(Vector2(cx, 22.0), 7.5, Color(0.62, 0.96, 0.99, 0.85))
			draw_circle(Vector2(cx, 22.0), 3.2, silver_hi)
		"specimen":
			draw_rect(Rect2(Vector2(24.0, cy + 4.0), Vector2(w - 48.0, 14.0)), silver_mid, true)
			draw_circle(Vector2(34.0, cy + 2.0), 7.0, silver_hi)
			for r_i in range(5):
				var rx := 46.0 + float(r_i) * 11.0
				draw_line(Vector2(rx, cy - 8.0), Vector2(rx + 4.0, cy + 6.0), silver_hi, 1.8)
		_:
			var m_out := PackedVector2Array()
			var m_pts := PackedVector2Array()
			for i in range(5):
				var a := -PI * 0.5 + float(i) * TAU / 5.0
				m_out.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * 20.0)
			for i in range(6):
				m_pts.append(m_out[(i * 2) % 5])
			draw_polyline(m_pts, silver_hi, 2.0, true)
			draw_circle(Vector2(cx, cy), 3.5, silver_mid)

	# Archival 1931 silver-gelatin plate emulsion border & brass album corner mounts
	for scan_y in range(8, int(h) - 6, 9):
		draw_line(Vector2(4.0, float(scan_y)), Vector2(w - 4.0, float(scan_y)), Color(0.95, 0.97, 1.0, 0.05), 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), silver_mid, false, 1.6)
	draw_rect(Rect2(Vector2(3.0, 3.0), size - Vector2(6.0, 6.0)), Color(0.12, 0.14, 0.16, 0.9), false, 1.0)
	var brass_mount := Color(0.78, 0.64, 0.32, 0.85)
	var cm := 8.0
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(cm, 0), Vector2(0, cm)]), brass_mount)
	draw_colored_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w - cm, 0), Vector2(w, cm)]), brass_mount)
	draw_colored_polygon(PackedVector2Array([Vector2(0, h), Vector2(cm, h), Vector2(0, h - cm)]), brass_mount)
	draw_colored_polygon(PackedVector2Array([Vector2(w, h), Vector2(w - cm, h), Vector2(w, h - cm)]), brass_mount)
