extends RefCounted
class_name StudyTextures
## Procedural high-detail cached ImageTextures for Chapter 0's realistic
## 1931 Miskatonic History Professor's Study (zero external asset dependencies).

static var _cache: Dictionary = {}


static func _cached(key: String, builder: Callable) -> ImageTexture:
	if not _cache.has(key):
		var img: Image = builder.call()
		# Mipmaps: the floor and wall textures are seen at grazing angles, where they otherwise shimmer
		if not img.has_mipmaps():
			img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func get_wood_normal() -> ImageTexture:
	return _cached("wood_normal", func() -> Image:
		var n := FastNoiseLite.new()
		n.seed = 4411
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.fractal_octaves = 3
		# 256 (was 128) at half the frequency: the same figure in the wood, twice as finely drawn
		n.frequency = 0.02
		var img := n.get_seamless_image(256, 256)
		img.bump_map_to_normal_map(1.9)
		return img
	)


static func get_plank_floor_albedo() -> ImageTexture:
	return _cached("plank_floor", func() -> Image:
		# 512 (was 256): the same eight oak boards a tile. Each board now has long fibre, its own
		# tone, a waxed paler middle where feet have polished it, dirt-dark edges at the seams,
		# and here and there a knot.
		var w := 512
		var h := 512
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var plank_h := 64
		for y in range(h):
			var row := int(y / plank_h)
			var local_y := y % plank_h
			var is_seam_h := local_y <= 1 or local_y >= plank_h - 2
			var joint_x := (row * 194 + 86) % w
			var knot_x := float((row * 151 + 60) % w)
			var knot_y := float(plank_h) * (0.30 + 0.40 * (float((row * 7) % 5) / 4.0))
			var has_knot := row % 3 != 1
			for x in range(w):
				var seg := 0 if x < joint_x else 1
				var hash_v := sin(float(row * 17 + seg * 31) * 12.9898) * 43758.5453
				var shade: float = hash_v - floorf(hash_v)
				var grain := sin(float(x) * 0.07 + float(y) * 0.325 + shade * 6.0) * 0.5 + 0.5
				var fh := sin(float(y) * 12.9898 + float(x / 11 + row * 53) * 78.233) * 43758.5453
				var fibre: float = fh - floorf(fh)
				var base := Color(0.24, 0.15, 0.085).lerp(Color(0.17, 0.10, 0.055), shade * 0.55 + grain * 0.20 + fibre * 0.09)
				var seam_d := float(mini(local_y, plank_h - 1 - local_y))
				base = base.darkened(0.22 * (1.0 - smoothstep(1.0, 9.0, seam_d))).lightened(0.045 * smoothstep(9.0, 26.0, seam_d))
				if has_knot:
					var kd := Vector2((float(x) - knot_x) * 0.55, float(local_y) - knot_y).length()
					if kd < 9.0:
						base = base.darkened(0.42 * (1.0 - kd / 9.0) + 0.10 * sin(kd * 2.2))
				if is_seam_h or abs(x - joint_x) <= 2:
					base = base.darkened(0.55)
				img.set_pixel(x, y, base)
		CampusTextures.scuff_floor(img, 31.0, 170)
		return img
	)


static func get_damask_wall_albedo() -> ImageTexture:
	return _cached("damask_wall", func() -> Image:
		var w := 128
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_base := Color(0.24, 0.115, 0.095)
		var c_stripe := Color(0.20, 0.092, 0.078)
		var c_motif := Color(0.28, 0.145, 0.112)
		for y in range(h):
			for x in range(w):
				var sx := x % 32
				var sy := y % 32
				var col := c_stripe if sx < 16 else c_base
				# Subtle diamond damask medallion in alternating stripes
				var dx := absf(float(sx - 8))
				var dy := absf(float(sy - 16))
				if sx < 16 and dx + dy * 0.7 < 6.0 and dx + dy * 0.7 > 3.2:
					col = c_motif
				elif sx >= 16:
					var dx2 := absf(float(sx - 24))
					var dy2 := absf(float((sy + 16) % 32 - 16))
					if dx2 + dy2 * 0.7 < 5.5 and dx2 + dy2 * 0.7 > 3.0:
						col = c_motif
				# Fine plaster weave noise
				var n := sin(float(x * 13 + y * 29)) * 0.012
				img.set_pixel(x, y, Color(clampf(col.r + n, 0.0, 1.0), clampf(col.g + n, 0.0, 1.0), clampf(col.b + n, 0.0, 1.0), 1.0))
		return img
	)


static func get_persian_rug_albedo() -> ImageTexture:
	return _cached("persian_rug", func() -> Image:
		# Aspect-matched 1024x128 (8:1) antique Persian hallway runner for the 19.4m x 1.86m Study floor
		var w := 1024
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_field := Color(0.35, 0.085, 0.095)
		var c_field_dark := Color(0.26, 0.06, 0.072)
		var c_navy := Color(0.085, 0.12, 0.20)
		var c_gold := Color(0.68, 0.52, 0.25)
		var c_ivory := Color(0.76, 0.69, 0.53)
		var c_sage := Color(0.16, 0.24, 0.18)

		# 5 evenly spaced runner medallions along the length
		var med_centers: Array[float] = [148.0, 330.0, 512.0, 694.0, 876.0]

		for y in range(h):
			var by := mini(y, h - 1 - y)
			for x in range(w):
				var bx := mini(x, w - 1 - x)
				# Scale X border distance slightly so left/right borders match top/bottom thickness in world space
				var edge := mini(int(float(bx) * 1.15), by)
				var col := c_field

				if edge < 3:
					col = c_navy
				elif edge < 6:
					col = c_ivory if ((x + y) / 2) % 2 == 0 else c_gold
				elif edge < 15:
					# Main antique navy border with delicate gold/crimson rosette repeat
					col = c_navy
					var rx := (x % 16) - 8
					var ry := (y % 12) - 6
					var rd := absf(float(rx)) + absf(float(ry))
					if rd < 3.0:
						col = c_gold
					elif absf(rd - 4.5) < 1.1:
						col = c_field
					elif absf(float(rx)) == 0 or absf(float(ry)) == 0:
						col = c_sage
				elif edge < 18:
					col = c_gold
				elif edge < 21:
					col = c_field_dark
				elif edge < 23:
					col = c_ivory if (x / 3 + y / 3) % 2 == 0 else c_gold
				else:
					# Inner crimson field with subtle lattice & 5 stepped-diamond medallions
					var lat := absf(float((x % 24) - 12)) + absf(float((y % 24) - 12))
					if absf(lat - 12.0) < 0.8:
						col = c_field_dark
					elif lat < 2.2:
						col = c_gold.lerp(c_field, 0.45)

					# Check distance to nearest medallion center (aspect-corrected in pixels)
					var best_d := 999.0
					for mc in med_centers:
						var dx := absf(float(x) - mc) * 0.72
						var dy := absf(float(y) - 64.0) * 1.12
						var d := dx + dy
						if d < best_d:
							best_d = d
					if best_d < 10.0:
						col = c_ivory
					elif best_d < 17.0:
						col = c_gold
					elif best_d < 27.0:
						col = c_navy
						if int(best_d) % 4 == 0 and (x + y) % 3 == 0:
							col = c_gold
					elif best_d < 31.0:
						col = c_ivory if (x + y) % 2 == 0 else c_gold
					elif best_d < 36.0:
						col = c_field_dark

				# Soft hand-knotted wool pile & subtle vintage wear along center walking lane
				var pile := (sin(float(x * 17 + y * 31) * 0.7) * 0.5 + 0.5) * 0.035 - 0.017
				var center_wear := clampf(1.0 - absf(float(y - 64)) / 48.0, 0.0, 1.0) * 0.03
				col = Color(
					clampf(col.r + pile + center_wear, 0.0, 1.0),
					clampf(col.g + pile + center_wear * 0.8, 0.0, 1.0),
					clampf(col.b + pile + center_wear * 0.6, 0.0, 1.0),
					1.0
				)
				img.set_pixel(x, y, col)
		return img
	)


static func get_brick_albedo() -> ImageTexture:
	return _cached("hearth_brick", func() -> Image:
		var w := 128
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_mortar := Color(0.24, 0.21, 0.18)
		var bh := 16
		var bw := 32
		for y in range(h):
			var row := int(y / bh)
			var ly := y % bh
			var off := (row % 2) * (bw / 2)
			for x in range(w):
				var lx := (x + off) % bw
				if ly < 2 or lx < 2:
					img.set_pixel(x, y, c_mortar)
				else:
					var bcol := int((x + off) / bw)
					var hv := sin(float(row * 19 + bcol * 37) * 7.31) * 4375.5
					var s: float = hv - floorf(hv)
					var col := Color(0.34, 0.14, 0.10).lerp(Color(0.22, 0.09, 0.07), s * 0.75)
					var grit := sin(float(x * 7 + y * 11)) * 0.02
					img.set_pixel(x, y, Color(clampf(col.r + grit, 0.0, 1.0), clampf(col.g + grit, 0.0, 1.0), clampf(col.b + grit, 0.0, 1.0), 1.0))
		return img
	)


static func get_arkham_map_albedo() -> ImageTexture:
	return _cached("arkham_map", func() -> Image:
		var w := 256
		var h := 160
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_paper := Color(0.84, 0.76, 0.59)
		var c_edge := Color(0.62, 0.50, 0.34)
		var c_sea := Color(0.74, 0.72, 0.60)
		var c_land := Color(0.76, 0.65, 0.47)
		var c_ink := Color(0.24, 0.17, 0.11)
		var c_red := Color(0.64, 0.16, 0.12)
		for y in range(h):
			for x in range(w):
				var u := float(x) / float(w)
				var v := float(y) / float(h)
				var vig := clampf(Vector2(u - 0.5, v - 0.5).length() * 1.4, 0.0, 1.0)
				var col := c_paper.lerp(c_edge, vig * 0.55)
				# Stylized Antarctic continent mass in center-right
				var d_cont := Vector2((u - 0.56) * 1.5, (v - 0.54) * 1.9).length()
				var coast := sin(atan2(v - 0.54, u - 0.56) * 5.0) * 0.08 + cos(u * 19.0) * 0.03
				if d_cont < 0.34 + coast:
					col = c_land.lerp(c_edge, vig * 0.35)
					if absf(d_cont - (0.34 + coast)) < 0.015:
						col = c_ink
				else:
					col = c_sea.lerp(c_edge, vig * 0.45)
				# Latitude / longitude graticule lines
				if x % 32 == 0 or y % 32 == 0:
					col = col.lerp(c_ink, 0.25)
				# Double neatline border
				var bx := mini(x, w - 1 - x)
				var by := mini(y, h - 1 - y)
				if bx == 6 or by == 6 or bx == 10 or by == 10:
					col = c_ink
				# Compass rose at bottom-left (u ~ 0.16, v ~ 0.74)
				var cr := Vector2(u - 0.16, (v - 0.74) * (float(h) / float(w)))
				if cr.length() < 0.075:
					if absf(cr.x) < 0.006 or absf(cr.y) < 0.006 or absf(cr.length() - 0.068) < 0.005:
						col = c_ink
					elif absf(absf(cr.x) - absf(cr.y)) < 0.005:
						col = c_red
				# Red dashed expedition route arc across Ross Sea into Mountains
				var route_y := 0.68 - sin((u - 0.25) * 4.5) * 0.22
				if u > 0.26 and u < 0.68 and absf(v - route_y) < 0.012 and (x / 6) % 2 == 0:
					col = c_red
				img.set_pixel(x, y, col)
		return img
	)


static func get_oil_portrait_albedo() -> ImageTexture:
	return _cached("oil_portrait", func() -> Image:
		var w := 128
		var h := 160
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_bg_dark := Color(0.16, 0.11, 0.08)
		var c_bg_warm := Color(0.42, 0.29, 0.18)
		var c_coat := Color(0.11, 0.09, 0.09)
		var c_skin := Color(0.84, 0.68, 0.54)
		var c_collar := Color(0.94, 0.90, 0.82)
		for y in range(h):
			for x in range(w):
				var u := float(x) / float(w)
				var v := float(y) / float(h)
				var glow := clampf(1.0 - Vector2((u - 0.5) * 1.4, (v - 0.36) * 1.2).length(), 0.0, 1.0)
				var col := c_bg_dark.lerp(c_bg_warm, glow * 0.75)
				# Shoulders & academic coat
				var sh := Vector2((u - 0.5) * 1.35, (v - 0.88) * 1.5).length()
				if sh < 0.52 and v > 0.52:
					col = c_coat.lerp(Color(0.18, 0.12, 0.09), clampf(0.5 - (u - 0.5), 0.0, 0.4))
				# White shirt collar V
				if v > 0.54 and v < 0.68 and absf(u - 0.5) < (0.68 - v) * 0.55:
					col = c_collar
				# Head oval with Rembrandt side-lighting
				var hd := Vector2((u - 0.5) * 2.7, (v - 0.38) * 2.1).length()
				if hd < 0.36:
					var shade := clampf((u - 0.36) * 2.4, 0.15, 1.0)
					col = c_skin.darkened(1.0 - shade * 0.85)
					# Hairline at top of head
					if v < 0.27 or (v < 0.34 and absf(u - 0.5) > 0.10):
						col = Color(0.14, 0.10, 0.08)
				# Subtle oil canvas brush texture
				var brush := sin(float(x * 3 + y * 5)) * 0.015
				img.set_pixel(x, y, Color(clampf(col.r + brush, 0.0, 1.0), clampf(col.g + brush, 0.0, 1.0), clampf(col.b + brush, 0.0, 1.0), 1.0))
		return img
	)


static func get_window_night_albedo() -> ImageTexture:
	return _cached("window_night", func() -> Image:
		var w := 192
		var h := 192
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_top := Color(0.06, 0.09, 0.16)
		var c_hor := Color(0.16, 0.19, 0.26)
		var c_roof := Color(0.04, 0.05, 0.07)
		var c_lit := Color(0.95, 0.72, 0.34)
		for y in range(h):
			for x in range(w):
				var u := float(x) / float(w)
				var v := float(y) / float(h)
				var col := c_top.lerp(c_hor, clampf(v * 1.15, 0.0, 1.0))
				# Soft autumn clouds
				var cloud := sin(u * 9.0 + v * 4.0) * cos(u * 5.0 - v * 3.0)
				if cloud > 0.25 and v < 0.55:
					col = col.lightened(0.08)
				# Distant Arkham gambrel roofs & campus gables silhouette
				var roof_h := 0.64 + sin(u * 14.0) * 0.05
				if u > 0.12 and u < 0.42:
					roof_h = 0.54 + absf(u - 0.27) * 0.85
				elif u > 0.56 and u < 0.88:
					roof_h = 0.52 + absf(u - 0.72) * 0.90
				if v > roof_h:
					col = c_roof
				# Warm glowing distant dorm/library windows across the quad
				for win in [Vector2(0.24, 0.74), Vector2(0.31, 0.74), Vector2(0.68, 0.72), Vector2(0.76, 0.72), Vector2(0.72, 0.82)]:
					if absf(u - win.x) < 0.018 and absf(v - win.y) < 0.028:
						col = c_lit
				# Subtle diagonal October rain streaks on the glass
				if (x + y * 3) % 37 == 0 and y % 5 < 3:
					col = col.lightened(0.12)
				img.set_pixel(x, y, col)
		return img
	)


static func get_clock_face_albedo() -> ImageTexture:
	return _cached("clock_face", func() -> Image:
		var s := 128
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		var c_ivory := Color(0.88, 0.83, 0.70)
		var c_rim := Color(0.66, 0.52, 0.24)
		var c_ink := Color(0.10, 0.09, 0.08)
		var center := Vector2(s * 0.5, s * 0.5)
		for y in range(s):
			for x in range(s):
				var p := Vector2(float(x), float(y)) - center
				var r := p.length() / (s * 0.5)
				var col := c_ivory
				if r > 0.92:
					col = c_rim
				elif absf(r - 0.84) < 0.025:
					col = c_ink
				elif r > 0.64 and r < 0.80:
					var ang := atan2(p.y, p.x)
					var sector := fmod(ang + PI * 2.0 + PI / 12.0, PI / 6.0) - PI / 12.0
					if absf(sector) < 0.055:
						col = c_ink
				# Hour hand (~10 o'clock) & minute hand (~2 o'clock)
				if r < 0.48:
					var a := atan2(p.y, p.x)
					if absf(a - (-2.55)) < 0.07:
						col = c_ink
				if r < 0.68:
					var a2 := atan2(p.y, p.x)
					if absf(a2 - (-0.52)) < 0.05:
						col = c_ink
				if r < 0.08:
					col = c_rim
				img.set_pixel(x, y, col)
		return img
	)


static func get_parchment_text_albedo() -> ImageTexture:
	return _cached("parchment_text", func() -> Image:
		var w := 128
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_paper := Color(0.87, 0.81, 0.68)
		var c_ink := Color(0.20, 0.16, 0.12)
		var c_red := Color(0.62, 0.14, 0.12)
		for y in range(h):
			for x in range(w):
				var col := c_paper
				if x > 14 and x < w - 14 and y > 16 and y < h - 16:
					if y > 20 and y < 25 and x < w - 34:
						col = c_red
					elif y > 32 and (y % 9 == 0 or y % 9 == 1):
						var line_len := w - 22 - ((y * 17) % 28)
						if x < line_len and ((x + y * 3) % 7) != 0:
							col = c_ink
				# Wax seal dot at bottom right
				if Vector2(float(x - 98), float(y - 102)).length() < 9.0:
					col = c_red
				img.set_pixel(x, y, col)
		return img
	)


static func get_cork_albedo() -> ImageTexture:
	return _cached("cork_albedo", func() -> Image:
		var w := 128
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				var h1 := sin(float(x * 19 + y * 37) * 0.43) * 4375.5
				var s: float = h1 - floorf(h1)
				var col := Color(0.45, 0.31, 0.18).lerp(Color(0.32, 0.21, 0.12), s)
				img.set_pixel(x, y, col)
		return img
	)


static func get_crate_wood_albedo() -> ImageTexture:
	return _cached("crate_wood", func() -> Image:
		var w := 128
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var slat := int(y / 26)
			var ly := y % 26
			for x in range(w):
				var grain := sin(float(x) * 0.18 + float(slat * 5)) * 0.04
				var col := Color(0.30 + grain, 0.21 + grain * 0.7, 0.13 + grain * 0.5)
				if ly < 2:
					col = Color(0.11, 0.075, 0.045)
				# Stenciled expedition stripe/label in center slat
				if y > 54 and y < 74 and x > 20 and x < 108:
					if (y == 56 or y == 72) or (y > 60 and y < 68 and (x / 5) % 2 == 0):
						col = Color(0.14, 0.11, 0.09)
				img.set_pixel(x, y, col)
		return img
	)
