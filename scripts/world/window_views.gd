class_name WindowViews
extends RefCounted
## What the campus windows look out on: a rainy October night in Arkham, drawn in layers so
## the parts can move separately. From back to front on the wall:
##   arkham_night  - sky, cloud, far gambrel roofs, the belfry and a lit university hall, wet quad
##   oak_branches  - a bare oak bough reaching across the glass (CampusAmbience sways it)
##   mist          - thin drifting mist (CampusAmbience scrolls it)
##   leading       - the lead cames, with condensation gathered at the edge of each pane
## Every texture is drawn for the exact shape of its window, so it maps 1:1 onto a QuadMesh
## with nothing stretched or cropped.

## Pixels drawn for the full height of a window.
const VIEW_H := 384

const SKY_TOP := Color(0.030, 0.046, 0.095)
const SKY_LOW := Color(0.200, 0.235, 0.325)
const TWILIGHT := Color(0.235, 0.330, 0.455)
const HAZE := Color(0.082, 0.102, 0.152)
const STONE := Color(0.026, 0.034, 0.052)
const STONE_LIT := Color(0.058, 0.070, 0.098)
const LAWN := Color(0.020, 0.030, 0.036)
const LIT := Color(0.98, 0.74, 0.36)
const LIT_DEEP := Color(0.93, 0.56, 0.24)
const BARK := Color(0.012, 0.015, 0.022)
const LEAD := Color(0.032, 0.032, 0.038)

static var _cache: Dictionary = {}


static func _cached(key: String, builder: Callable) -> ImageTexture:
	if not _cache.has(key):
		var img: Image = builder.call()
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## Pixel size of a texture for a window `aspect` times as wide as it is tall.
static func size_for(aspect: float) -> Vector2i:
	return Vector2i(maxi(48, int(round(float(VIEW_H) * aspect))), VIEW_H)


# ----------------------------------------------------------------------------
# Drawing helpers (whole spans at a time; per-pixel work is kept to small areas)
# ----------------------------------------------------------------------------

static func _rect(img: Image, x: float, y: float, w: float, h: float, col: Color) -> void:
	var r := Rect2i(int(round(x)), int(round(y)), maxi(1, int(round(w))), maxi(1, int(round(h)))).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, col)


## Filled polygon (even-odd), one horizontal span at a time.
static func _poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var lo := pts[0].y
	var hi := pts[0].y
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var w := img.get_width()
	var y0 := maxi(0, int(floor(lo)))
	var y1 := mini(img.get_height() - 1, int(ceil(hi)))
	var xs := PackedFloat32Array()
	for y in range(y0, y1 + 1):
		var yc := float(y) + 0.5
		xs.clear()
		for i in range(n):
			var a := pts[i]
			var b := pts[(i + 1) % n]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var xa := clampi(int(round(xs[k])), 0, w)
			var xb := clampi(int(round(xs[k + 1])), 0, w)
			if xb > xa:
				img.fill_rect(Rect2i(xa, y, xb - xa, 1), col)


static func _line(img: Image, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var nrm := Vector2(-d.y, d.x).normalized() * maxf(0.6, width * 0.5)
	_poly(img, PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm]), col)


## Adds light round a point (lit windows, the quad lamp, the hidden moon).
static func _glow(img: Image, c: Vector2, radius: float, col: Color, strength: float) -> void:
	var x0 := maxi(0, int(c.x - radius))
	var x1 := mini(img.get_width() - 1, int(c.x + radius))
	var y0 := maxi(0, int(c.y - radius))
	var y1 := mini(img.get_height() - 1, int(c.y + radius))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x), float(y)).distance_to(c) / radius
			if d < 1.0:
				var k := (1.0 - d) * (1.0 - d) * strength
				var p := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(p.r + col.r * k, p.g + col.g * k, p.b + col.b * k, p.a))


## A window of small panes: lit amber, or dark with a hint of glass.
static func _paned_window(img: Image, x: float, y: float, w: float, h: float, lit: bool, warm: Color, wall: Color) -> void:
	_rect(img, x, y, w, h, warm if lit else wall.lightened(0.07))
	if w >= 5.0:
		_rect(img, x + w * 0.5 - 0.5, y, 1.0, h, wall)
	if h >= 8.0:
		_rect(img, x, y + h * 0.36, w, 1.0, wall)
		if h >= 14.0:
			_rect(img, x, y + h * 0.68, w, 1.0, wall)


## A house end-on with a gambrel roof and a chimney.
static func _gambrel(img: Image, x: float, base: float, w: float, wall_h: float, roof_h: float, col: Color) -> void:
	var eave := base - wall_h
	_poly(img, PackedVector2Array([
		Vector2(x, base), Vector2(x, eave), Vector2(x + w * 0.16, eave - roof_h * 0.58), Vector2(x + w * 0.5, eave - roof_h),
		Vector2(x + w * 0.84, eave - roof_h * 0.58), Vector2(x + w, eave), Vector2(x + w, base),
	]), col)
	_rect(img, x + w * 0.66, eave - roof_h * 1.12, maxf(2.0, w * 0.10), roof_h * 0.6, col)


# ----------------------------------------------------------------------------
# The layers
# ----------------------------------------------------------------------------

## The view itself. `variant` moves the buildings about so no two windows match;
## `sky_only` is for the small tracery lights above a lancet, which see only cloud.
static func arkham_night(variant: int, aspect: float, sky_only: bool = false) -> ImageTexture:
	var key := "night_%d_%d_%s" % [variant, int(round(aspect * 100.0)), "sky" if sky_only else "view"]
	return _cached(key, func() -> Image:
		var px := size_for(aspect)
		var w := px.x
		var h := px.y
		var fh := float(h)
		var fw := float(w)
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1931 + variant * 7919
		var flip := variant % 2 == 1 # belfry on the right, hall on the left

		# 1. Sky, darkest overhead
		for y in range(h):
			var t := clampf(float(y) / (fh * 0.80), 0.0, 1.0)
			# the last of an October dusk: a cold steel-blue band low over the roofs (kept cool, never warm)
			var dusk := smoothstep(0.62, 0.96, t) * (1.0 - smoothstep(0.96, 1.0, t) * 0.35)
			img.fill_rect(Rect2i(0, y, w, 1), SKY_TOP.lerp(SKY_LOW, t * t).lerp(TWILIGHT, dusk * 0.55))

		# 2. Torn rain cloud, drawn small and enlarged, brightest where the moon is behind it
		var cw := maxi(16, w / 4)
		var ch := maxi(16, int(fh * 0.80) / 4)
		var noise := FastNoiseLite.new()
		noise.seed = 31 + variant * 13
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.045
		noise.fractal_octaves = 4
		var moon := Vector2((0.30 if flip else 0.70) * float(cw), 0.22 * float(ch))
		var cloud := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		for y in range(ch):
			var fade := 1.0 - clampf((float(y) / float(ch) - 0.72) / 0.28, 0.0, 1.0)
			for x in range(cw):
				var n := noise.get_noise_2d(float(x) * 1.0, float(y) * 2.1) * 0.5 + 0.5
				var a := clampf((n - 0.40) * 2.6, 0.0, 1.0) * fade
				var m := clampf(1.0 - Vector2(float(x), float(y)).distance_to(moon) / (float(cw) * 0.75), 0.0, 1.0)
				var under := noise.get_noise_2d(float(x) * 1.0 + 3.0, float(y) * 2.1 - 5.0) * 0.5 + 0.5
				var lum := 0.11 + 0.10 * under + 0.26 * m * m
				cloud.set_pixel(x, y, Color(lum * 0.86, lum * 0.93, lum * 1.12, a * 0.86))
		cloud.resize(w, int(fh * 0.80), Image.INTERPOLATE_BILINEAR)
		img.blend_rect(cloud, Rect2i(0, 0, w, int(fh * 0.80)), Vector2i(0, 0))
		if sky_only:
			return img

		# 3. The far side of town: gambrel roofs and one steeple, grey with distance
		var far_base := fh * 0.815
		var fx := -rng.randf_range(4.0, 18.0)
		while fx < fw:
			var hw := rng.randf_range(0.085, 0.14) * fh
			_gambrel(img, fx, far_base, hw, rng.randf_range(0.035, 0.065) * fh, rng.randf_range(0.035, 0.055) * fh, HAZE)
			if rng.randf() < 0.45:
				_rect(img, fx + hw * 0.30, far_base - 0.030 * fh, 3.0, 3.0, LIT_DEEP.darkened(0.35))
			fx += hw * rng.randf_range(0.80, 1.05)
		var sx := (0.60 if flip else 0.40) * fw
		_rect(img, sx - 0.016 * fh, far_base - 0.15 * fh, 0.032 * fh, 0.15 * fh, HAZE)
		_poly(img, PackedVector2Array([Vector2(sx - 0.020 * fh, far_base - 0.15 * fh), Vector2(sx, far_base - 0.27 * fh), Vector2(sx + 0.020 * fh, far_base - 0.15 * fh)]), HAZE)

		# 4. Mist lying between the town and the college
		var band_h := int(fh * 0.20)
		var band := Image.create(1, band_h, false, Image.FORMAT_RGBA8)
		for y in range(band_h):
			var t2 := float(y) / float(band_h - 1)
			band.set_pixel(0, y, Color(0.34, 0.39, 0.50, 0.46 * sin(t2 * PI)))
		band.resize(w, band_h, Image.INTERPOLATE_NEAREST)
		img.blend_rect(band, Rect2i(0, 0, w, band_h), Vector2i(0, int(fh * 0.69)))

		# 5. The college across the quad: a long hall with lit study windows...
		var ground := fh * 0.875
		var hall_w := clampf(fw * 0.62, 0.34 * fh, 0.80 * fh)
		var hall_x := (-0.06 * fh) if flip else (fw - hall_w + 0.06 * fh)
		var wall_top := ground - 0.215 * fh
		var ridge := wall_top - 0.085 * fh
		_rect(img, hall_x, wall_top, hall_w, ground - wall_top, STONE)
		_poly(img, PackedVector2Array([Vector2(hall_x - 3.0, wall_top), Vector2(hall_x + 0.045 * fh, ridge), Vector2(hall_x + hall_w - 0.045 * fh, ridge), Vector2(hall_x + hall_w + 3.0, wall_top)]), STONE)
		for ci in range(3):
			var cx := hall_x + hall_w * (0.18 + 0.30 * float(ci))
			_rect(img, cx, ridge - 0.050 * fh, 0.026 * fh, 0.060 * fh, STONE)
			_rect(img, cx - 1.0, ridge - 0.054 * fh, 0.026 * fh + 2.0, 2.0, STONE)
		var lit_spots: Array[Vector2] = []
		var win_w := 0.024 * fh
		var win_h := 0.044 * fh
		var step := 0.058 * fh
		var cols := int((hall_w - 0.05 * fh) / step)
		for row in range(2):
			var wy := wall_top + (0.028 + 0.090 * float(row)) * fh
			for c in range(cols):
				var wx := hall_x + 0.035 * fh + float(c) * step
				var is_lit := rng.randf() < 0.52
				_paned_window(img, wx, wy, win_w, win_h, is_lit, LIT if rng.randf() < 0.6 else LIT_DEEP, STONE)
				if is_lit:
					lit_spots.append(Vector2(wx + win_w * 0.5, wy + win_h * 0.5))
		# dormers in the roof, one of them lit
		for di in range(maxi(1, cols / 3)):
			var dx := hall_x + hall_w * (float(di) + 0.5) / float(maxi(1, cols / 3)) - 0.02 * fh
			var dy := wall_top - 0.052 * fh
			_rect(img, dx, dy, 0.040 * fh, 0.052 * fh, STONE)
			_poly(img, PackedVector2Array([Vector2(dx - 2.0, dy), Vector2(dx + 0.020 * fh, dy - 0.030 * fh), Vector2(dx + 0.040 * fh + 2.0, dy)]), STONE)
			var d_lit := di == (variant % maxi(1, cols / 3))
			_paned_window(img, dx + 0.010 * fh, dy + 0.010 * fh, 0.020 * fh, 0.030 * fh, d_lit, LIT_DEEP, STONE)
			if d_lit:
				lit_spots.append(Vector2(dx + 0.020 * fh, dy + 0.025 * fh))

		# ...and the Gothic belfry, its louvres dark and its clock faintly lit
		var tw := 0.105 * fh
		var tx := (fw - 0.20 * fh - tw) if flip else (0.20 * fh)
		tx = clampf(tx, 4.0, fw - tw - 4.0)
		var t_top := ground - 0.46 * fh
		_rect(img, tx, t_top, tw, ground - t_top, STONE)
		for bx in [tx - 0.012 * fh, tx + tw]: # stepped buttresses
			_rect(img, bx, ground - 0.30 * fh, 0.012 * fh, 0.30 * fh, STONE)
			_rect(img, bx - 0.006 * fh if bx < tx else bx + 0.012 * fh, ground - 0.16 * fh, 0.006 * fh, 0.16 * fh, STONE)
		_rect(img, tx + 1.0, t_top + 2.0, 0.020 * fh, ground - t_top, STONE_LIT) # the moonlit edge
		for li in range(2): # louvred belfry lancets
			var lx := tx + tw * (0.22 + 0.36 * float(li))
			var lw := tw * 0.20
			_rect(img, lx, t_top + 0.060 * fh, lw, 0.085 * fh, Color(0.008, 0.010, 0.016))
			_poly(img, PackedVector2Array([Vector2(lx, t_top + 0.060 * fh), Vector2(lx + lw * 0.5, t_top + 0.030 * fh), Vector2(lx + lw, t_top + 0.060 * fh)]), Color(0.008, 0.010, 0.016))
			for slat in range(5):
				_rect(img, lx, t_top + (0.066 + 0.016 * float(slat)) * fh, lw, 1.0, STONE_LIT)
		var clock := Vector2(tx + tw * 0.5, t_top + 0.195 * fh)
		_poly(img, _disc(clock, 0.026 * fh), Color(0.42, 0.37, 0.25))
		_line(img, clock, clock + Vector2(0.0, -0.018 * fh), 1.2, STONE)
		_line(img, clock, clock + Vector2(0.012 * fh, 0.004 * fh), 1.2, STONE)
		_rect(img, tx - 2.0, t_top - 2.0, tw + 4.0, 3.0, STONE) # parapet
		for pi in range(2): # corner pinnacles
			var pxx := tx + (0.0 if pi == 0 else tw - 0.018 * fh)
			_poly(img, PackedVector2Array([Vector2(pxx, t_top), Vector2(pxx + 0.009 * fh, t_top - 0.055 * fh), Vector2(pxx + 0.018 * fh, t_top)]), STONE)
		_poly(img, PackedVector2Array([Vector2(tx + tw * 0.14, t_top), Vector2(tx + tw * 0.5, t_top - 0.215 * fh), Vector2(tx + tw * 0.86, t_top)]), STONE)
		_line(img, Vector2(tx + tw * 0.5, t_top - 0.215 * fh), Vector2(tx + tw * 0.5, t_top - 0.245 * fh), 1.2, STONE)
		_paned_window(img, tx + tw * 0.38, ground - 0.13 * fh, tw * 0.24, 0.050 * fh, true, LIT_DEEP, STONE)
		lit_spots.append(Vector2(tx + tw * 0.5, ground - 0.105 * fh))

		# 6. The wet quad: lawn, a flagged path, and one gas lamp in its own pool of light
		_rect(img, 0.0, ground, fw, fh - ground, LAWN)
		_poly(img, PackedVector2Array([Vector2(fw * 0.30, fh), Vector2(fw * 0.46, ground), Vector2(fw * 0.54, ground), Vector2(fw * 0.74, fh)]), LAWN.lightened(0.045))
		var lamp := Vector2(fw * (0.34 if flip else 0.66), ground - 0.085 * fh)
		_line(img, Vector2(lamp.x, ground + 0.02 * fh), lamp, 1.6, Color(0.008, 0.010, 0.014))
		_rect(img, lamp.x - 2.0, lamp.y - 5.0, 4.0, 5.0, LIT)
		_glow(img, lamp + Vector2(0.0, -2.0), 0.070 * fh, LIT, 0.55)
		_glow(img, Vector2(lamp.x, ground + 0.035 * fh), 0.090 * fh, LIT_DEEP, 0.16)

		# 7. Lamplight spilling from the lit windows into the wet air
		for spot in lit_spots:
			_glow(img, spot, 0.040 * fh, LIT_DEEP, 0.20)
		_glow(img, clock, 0.050 * fh, Color(0.9, 0.8, 0.5), 0.10)

		# 8. Rain falling at a slant through the light
		for _i in range(int(fw * 0.5)):
			var rx := rng.randf_range(0.0, fw)
			var ry := rng.randf_range(0.0, fh)
			var ln := rng.randi_range(7, 15)
			for j in range(ln):
				var qx := int(rx - float(j) * 0.32)
				var qy := int(ry + float(j))
				if qx >= 0 and qx < w and qy >= 0 and qy < h:
					var p := img.get_pixel(qx, qy)
					img.set_pixel(qx, qy, p.lerp(Color(0.62, 0.70, 0.84), 0.075))
		return img
	)


static func _disc(c: Vector2, r: float, sides: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(sides):
		var a := TAU * float(i) / float(sides)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func _bough(img: Image, rng: RandomNumberGenerator, from: Vector2, angle: float, length: float, width: float, depth: int, tips: Array[Vector2]) -> void:
	var to := from + Vector2(cos(angle), -sin(angle)) * length
	_line(img, from, to, width, BARK)
	if depth <= 0 or length < 5.0:
		tips.append(to)
		return
	var forks := 3 if rng.randf() < 0.22 else 2
	for i in range(forks):
		var turn := (float(i) - float(forks - 1) * 0.5) * rng.randf_range(0.55, 0.85) + rng.randf_range(-0.12, 0.12)
		_bough(img, rng, to, angle + turn, length * rng.randf_range(0.60, 0.80), maxf(1.0, width * 0.66), depth - 1, tips)


## A bare oak bough reaching in from one side, with the last few rust leaves still on it.
## Transparent everywhere else. It comes from the side away from the belfry.
static func oak_branches(variant: int, aspect: float) -> ImageTexture:
	return _cached("oak_%d_%d" % [variant, int(round(aspect * 100.0))], func() -> Image:
		var px := size_for(aspect)
		var img := Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(BARK.r, BARK.g, BARK.b, 0.0))
		var fh := float(px.y)
		var fw := float(px.x)
		var rng := RandomNumberGenerator.new()
		rng.seed = 404 + variant * 131
		var from_right := variant % 2 == 0 # the belfry is on the left when variant is even
		var tips: Array[Vector2] = []
		var reach := minf(0.30 * fh, fw * 0.42)
		var root := Vector2(fw + 5.0 if from_right else -5.0, fh * 0.66)
		_bough(img, rng, root, (PI - 0.62) if from_right else 0.62, reach, 7.5, 5, tips)
		# a lighter bough dipping in from the top corner
		_bough(img, rng, Vector2(fw + 4.0 if from_right else -4.0, fh * 0.10), (PI + 0.40) if from_right else -0.40, reach * 0.70, 4.5, 4, tips)
		for i in range(mini(9, tips.size())):
			var tip := tips[rng.randi_range(0, tips.size() - 1)]
			_poly(img, PackedVector2Array([tip, tip + Vector2(3.0, 2.0), tip + Vector2(1.0, 5.5), tip + Vector2(-2.0, 3.0)]), Color(0.30, 0.13, 0.05, 1.0) if i % 2 == 0 else Color(0.20, 0.10, 0.04, 1.0))
		return img
	)


## Thin mist, tiling left to right so it can drift for ever.
static func mist() -> ImageTexture:
	return _cached("mist", func() -> Image:
		var w := 128
		var h := 96
		var noise := FastNoiseLite.new()
		noise.seed = 77
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.022
		noise.fractal_octaves = 3
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var v := float(y) / float(h - 1)
			# thickest low over the quad, nothing against the sky
			var where := smoothstep(0.45, 0.78, v) * smoothstep(1.0, 0.90, v)
			for x in range(w):
				var u := float(x) / float(w)
				var a := noise.get_noise_2d(float(x), float(y) * 1.8)
				var b := noise.get_noise_2d(float(x - w), float(y) * 1.8)
				var n := lerpf(a, b, u) * 0.5 + 0.5
				img.set_pixel(x, y, Color(0.62, 0.68, 0.80, clampf((n - 0.30) * 1.7, 0.0, 1.0) * where))
		return img
	)


## The lead cames of the window, with breath-fog gathered round the edge of every pane.
## `size_m` is the window in metres, so panes come out a sensible size whatever its shape.
static func leading(size_m: Vector2, diamond: bool) -> ImageTexture:
	var key := "lead_%d_%d_%s" % [int(round(size_m.x * 100.0)), int(round(size_m.y * 100.0)), "d" if diamond else "s"]
	return _cached(key, func() -> Image:
		var px := size_for(size_m.x / size_m.y)
		var w := px.x
		var h := px.y
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.80, 0.86, 0.94, 0.0))
		# fog that thickens toward a pane's edge, most of all along its bottom
		var halo := Image.create(24, 24, false, Image.FORMAT_RGBA8)
		for y in range(24):
			for x in range(24):
				var u := absf(float(x) - 11.5) / 11.5
				var v := (float(y) - 11.5) / 11.5
				var edge := maxf(u, absf(v))
				halo.set_pixel(x, y, Color(0.80, 0.86, 0.94, clampf(0.055 * pow(edge, 3.2) + 0.085 * pow(maxf(0.0, v), 3.0), 0.0, 0.13)))
		var came := maxf(2.0, float(h) / size_m.y * 0.011)
		if diamond:
			var whole := halo.duplicate() as Image
			whole.resize(w, h, Image.INTERPOLATE_BILINEAR)
			img.blend_rect(whole, Rect2i(0, 0, w, h), Vector2i(0, 0))
			var cell := float(h) / size_m.y * 0.20 # a quarrel about 20 cm across
			var k := -float(h)
			while k < float(w) + float(h):
				_line(img, Vector2(k, 0.0), Vector2(k + float(h) * 0.5, float(h)), came, LEAD)
				_line(img, Vector2(k + float(h) * 0.5, 0.0), Vector2(k, float(h)), came, LEAD)
				k += cell
		else:
			var cols := maxi(2, int(round(size_m.x / 0.28)))
			var rows := maxi(3, int(round(size_m.y / 0.34)))
			var pw := float(w) / float(cols)
			var ph := float(h) / float(rows)
			for r in range(rows):
				for c in range(cols):
					var pane := halo.duplicate() as Image
					pane.resize(maxi(2, int(ceil(pw))), maxi(2, int(ceil(ph))), Image.INTERPOLATE_BILINEAR)
					img.blend_rect(pane, Rect2i(0, 0, pane.get_width(), pane.get_height()), Vector2i(int(float(c) * pw), int(float(r) * ph)))
			for c in range(1, cols):
				_rect(img, float(c) * pw - came * 0.5, 0.0, came, float(h), LEAD)
			for r in range(1, rows):
				_rect(img, 0.0, float(r) * ph - came * 0.5, float(w), came, LEAD)
		return img
	)


## Daytime October view of Arkham through the campus windows:
## - mood == "morning": pale cool October sun & crisp blue-ivory clouds (Faculty Lounge, Scene 2)
## - mood == "afternoon": warm pale-gold October afternoon sky (Orne Library, Scene 3)
static func arkham_day(mood: String, variant: int, aspect: float, sky_only: bool = false) -> ImageTexture:
	var key := "day_%s_%d_%d_%s" % [mood, variant, int(round(aspect * 100.0)), "s" if sky_only else "f"]
	return _cached(key, func() -> Image:
		var px := size_for(aspect)
		var w := px.x
		var h := px.y
		var fw := float(w)
		var fh := float(h)
		var is_aft := mood == "afternoon"
		var top_col := Color(0.36, 0.44, 0.56) if not is_aft else Color(0.46, 0.44, 0.42)
		var mid_col := Color(0.62, 0.69, 0.78) if not is_aft else Color(0.76, 0.66, 0.48)
		var low_col := Color(0.80, 0.84, 0.88) if not is_aft else Color(0.92, 0.79, 0.54)
		var roof_col := Color(0.18, 0.21, 0.26) if not is_aft else Color(0.22, 0.19, 0.16)
		var hall_col := Color(0.12, 0.14, 0.18) if not is_aft else Color(0.15, 0.13, 0.11)
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var t := float(y) / float(maxi(1, h - 1))
			var col := top_col.lerp(mid_col, clampf(t / 0.55, 0.0, 1.0)) if t < 0.55 else mid_col.lerp(low_col, clampf((t - 0.55) / 0.45, 0.0, 1.0))
			img.fill_rect(Rect2i(0, y, w, 1), col)

		# Pale autumn sun disc / soft atmospheric glow
		var sun_x := fw * (0.72 if (variant % 2 == 0) else 0.30)
		var sun_y := fh * (0.36 if is_aft else 0.28)
		var glow := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var glow_r := fh * 0.42
		var sun_tint := Color(1.0, 0.88, 0.58) if is_aft else Color(0.94, 0.96, 1.0)
		for y in range(h):
			for x in range(w):
				var d := Vector2(float(x) - sun_x, float(y) - sun_y).length() / maxf(1.0, glow_r)
				if d < 1.0:
					var g := (1.0 - d) * (1.0 - d)
					glow.set_pixel(x, y, Color(sun_tint.r, sun_tint.g, sun_tint.b, g * (0.48 if is_aft else 0.36)))
		img.blend_rect(glow, Rect2i(0, 0, w, h), Vector2i(0, 0))
		if sky_only:
			return img

		# Distant autumn campus roofs & belfry silhouette in soft aerial perspective
		var rng := RandomNumberGenerator.new()
		rng.seed = 4100 + variant * 131
		var far_base := fh * 0.84
		var fx := -6.0
		while fx < fw:
			var hw := rng.randf_range(0.10, 0.16) * fh
			_gambrel(img, fx, far_base, hw, rng.randf_range(0.04, 0.07) * fh, rng.randf_range(0.035, 0.055) * fh, roof_col)
			fx += hw * rng.randf_range(0.82, 1.04)
		var ground := fh * 0.90
		var tw := 0.095 * fh
		var tx := fw * (0.24 if (variant % 2 == 0) else 0.66)
		var t_top := ground - 0.36 * fh
		_rect(img, tx, t_top, tw, ground - t_top, hall_col)
		_poly(img, PackedVector2Array([Vector2(tx + tw * 0.12, t_top), Vector2(tx + tw * 0.5, t_top - 0.16 * fh), Vector2(tx + tw * 0.88, t_top)]), hall_col)
		_rect(img, 0.0, ground, fw, fh - ground, hall_col.darkened(0.15))
		return img
	)

