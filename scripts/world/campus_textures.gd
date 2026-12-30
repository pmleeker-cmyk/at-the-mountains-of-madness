extends RefCounted
class_name CampusTextures
## Procedural textures for the three Chapter 0 campus rooms (Study, Orne Library,
## Faculty Lounge). Everything is generated once and cached; no image files.

static var _cache: Dictionary = {}


static func _cached(key: String, builder: Callable) -> ImageTexture:
	if not _cache.has(key):
		var img: Image = builder.call()
		if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
			img.convert(Image.FORMAT_RGBA8)
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func _hash(a: float, b: float) -> float:
	var v := sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


## Greyscale wood grain (multiplied by the material colour); tiles in both directions.
static func grain() -> ImageTexture:
	return _cached("grain", func() -> Image:
		# 256 (was 128): the same eleven rings a tile, drawn twice as finely, plus open pores along
		# the grain and broad patches where a century of hands and dusters has lightened the finish.
		var s := 256
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var ring := sin(TAU * (v * 11.0 + 0.30 * sin(TAU * u * 2.0) + 0.16 * sin(TAU * (u * 5.0 + v * 3.0))))
				var fine := sin(TAU * (v * 47.0 + 0.5 * sin(TAU * u * 3.0)))
				var pore := 0.045 if _hash(float(x / 7), float(y) * 1.7) > 0.90 else 0.0
				var worn := 0.030 * sin(TAU * (u + 0.2 * sin(TAU * v))) * sin(TAU * (v * 2.0 + 0.13))
				var g := 0.84 + ring * 0.10 + fine * 0.035 - pore + worn + (_hash(float(x), float(y)) - 0.5) * 0.04
				g = clampf(g, 0.0, 1.0)
				img.set_pixel(x, y, Color(g, g * 0.985, g * 0.97))
		return img
	)


## Roughness to go with grain(): the dense late wood of each ring takes the polish, the open early
## wood between stays duller, so a lamp's sheen breaks along the grain instead of lying flat.
static func grain_rough() -> ImageTexture:
	return _cached("grain_rough", func() -> Image:
		# 256 (was 128), matching grain(). The worn patches of grain() are also the polished ones.
		var s := 256
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var ring := sin(TAU * (v * 11.0 + 0.30 * sin(TAU * u * 2.0) + 0.16 * sin(TAU * (u * 5.0 + v * 3.0))))
				var worn := sin(TAU * (u + 0.2 * sin(TAU * v))) * sin(TAU * (v * 2.0 + 0.13))
				var r := clampf(0.85 - ring * 0.14 - worn * 0.05 + (_hash(float(x), float(y)) - 0.5) * 0.04, 0.0, 1.0)
				img.set_pixel(x, y, Color(r, r, r))
		return img
	)


static func _patina_noise() -> Image:
	var n := FastNoiseLite.new()
	n.seed = 1931
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.fractal_octaves = 3
	n.frequency = 0.030
	return n.get_seamless_image(128, 128)


## Tarnish for brass and gilt (multiplied by the metal's colour): mostly clean, with soft
## brown-green blooms where hands and polish never reach.
static func patina() -> ImageTexture:
	return _cached("patina", func() -> Image:
		var src := _patina_noise()
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var t := smoothstep(0.24, 0.46, src.get_pixel(x, y).r)
				img.set_pixel(x, y, Color(0.62, 0.66, 0.50).lerp(Color.WHITE, t))
		return img
	)


## Roughness to go with patina(): the tarnished blooms are dull, the clean metal keeps its shine.
static func patina_rough() -> ImageTexture:
	return _cached("patina_rough", func() -> Image:
		var src := _patina_noise()
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var r := lerpf(1.0, 0.66, smoothstep(0.24, 0.46, src.get_pixel(x, y).r))
				img.set_pixel(x, y, Color(r, r, r))
		return img
	)


## Knotted wool for a rug whose picture is w x h pixels: one raised knot every few pixels, in rows
## that are offset like a real weave. Made at the rug's own size so it maps 1:1 with the pattern.
static func weave_normal(w: int, h: int) -> ImageTexture:
	return _cached("weave_%dx%d" % [w, h], func() -> Image:
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var row := y / 4
			for x in range(w):
				var kx := float((x + (row % 2) * 2) % 4) / 4.0
				var ky := float(y % 4) / 4.0
				var knot := sin(PI * kx) * sin(PI * ky)
				var g := clampf(0.25 + 0.65 * knot + (_hash(float(x), float(y)) - 0.5) * 0.10, 0.0, 1.0)
				img.set_pixel(x, y, Color(g, g, g))
		img.bump_map_to_normal_map(2.4)
		img.generate_mipmaps()
		return img
	)


## Normal map laid out exactly like flagstone(): each flag is a slightly dished slab and the
## mortar joints between them are cut in, so the joints catch the light.
static func flagstone_normal() -> ImageTexture:
	return _cached("flagstone_normal", func() -> Image:
		var s := 256
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		var rh := s / 4
		for y in range(s):
			var row := y / rh
			var ly := y % rh
			for x in range(s):
				var fx := (x + (row % 2) * 64) % s
				var lx := fx % 128
				# distance in pixels to the nearest joint, on either axis
				var edge := float(mini(mini(ly, rh - 1 - ly), mini(lx, 127 - lx)))
				var g := smoothstep(0.0, 5.0, edge) * 0.80 + (_hash(float(x), float(y)) - 0.5) * 0.06 + 0.10
				img.set_pixel(x, y, Color(g, g, g))
		img.bump_map_to_normal_map(5.0)
		return img
	)


## Fine pebbled normal map for leather and cloth.
static func fine_normal() -> ImageTexture:
	return _cached("fine_normal", func() -> Image:
		var n := FastNoiseLite.new()
		n.seed = 911
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.11
		var img := n.get_seamless_image(128, 128)
		img.bump_map_to_normal_map(2.2)
		return img
	)


## Soft rolling normal map for stone and plaster.
static func stone_normal() -> ImageTexture:
	return _cached("stone_normal", func() -> Image:
		var n := FastNoiseLite.new()
		n.seed = 77
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.fractal_octaves = 4
		n.frequency = 0.035
		var img := n.get_seamless_image(128, 128)
		img.bump_map_to_normal_map(3.0)
		return img
	)


## Mottled greyscale for cut stone (multiplied by the material colour).
static func stone_mottle() -> ImageTexture:
	return _cached("stone_mottle", func() -> Image:
		var n := FastNoiseLite.new()
		n.seed = 1931
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.fractal_octaves = 4
		n.frequency = 0.03
		var src := n.get_seamless_image(128, 128)
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var g := 0.80 + src.get_pixel(x, y).r * 0.24 + (_hash(float(x), float(y)) - 0.5) * 0.06
				img.set_pixel(x, y, Color(g, g, g * 0.98))
		return img
	)


## Wallpaper: narrow stripes with an ogee damask motif, in the two given tones.
static func damask(key: String, base: Color, motif: Color) -> ImageTexture:
	return _cached("damask_" + key, func() -> Image:
		var s := 256 # was 128: the ogee outlines were visibly stepped at arm's length
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var col := base
				if int(u * 16.0) % 2 == 0:
					col = base.darkened(0.06)
				# two interlocking ogee medallions per tile
				for c in [Vector2(0.25, 0.25), Vector2(0.75, 0.75)]:
					var du := absf(u - c.x)
					var dv := absf(v - c.y)
					du = minf(du, 1.0 - du)
					dv = minf(dv, 1.0 - dv)
					var d := du / 0.17 + dv / 0.23
					if d < 1.0:
						var t := 0.55 if d > 0.72 or d < 0.34 else 0.22
						col = col.lerp(motif, t)
					elif absf(du - 0.25) < 0.012 and dv < 0.20:
						col = col.lerp(motif, 0.35)
				# laid-paper fibre and a slow uneven fade, so a whole wall is never one flat value
				var paper := (_hash(float(x), float(y)) - 0.5) * 0.028 + (_hash(float(x / 3), float(y) * 0.5) - 0.5) * 0.014
				var fade := 0.016 * sin(TAU * (u + 0.25)) * sin(TAU * v)
				img.set_pixel(x, y, Color(col.r + paper + fade, col.g + paper + fade, col.b + paper + fade * 0.6))
		return img
	)


## Stone flag floor for the library: offset rows of large worn flags.
static func flagstone() -> ImageTexture:
	return _cached("flagstone", func() -> Image:
		var s := 256
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		var rows := 4
		var rh := s / rows
		for y in range(s):
			var row := y / rh
			var ly := y % rh
			for x in range(s):
				var off := (row % 2) * 64
				var fx := (x + off) % s
				var col_i := fx / 128
				var lx := fx % 128
				var shade := _hash(float(row * 7 + col_i), 3.0)
				var c := Color(0.36, 0.34, 0.31).lerp(Color(0.27, 0.26, 0.245), shade)
				var wear := sin(float(x) * 0.09 + shade * 9.0) * sin(float(y) * 0.07 + shade * 4.0) * 0.03
				var grit := (_hash(float(x), float(y)) - 0.5) * 0.05
				c = Color(c.r + wear + grit, c.g + wear + grit, c.b + wear + grit)
				# each flag is trodden pale in its middle and stays dark and damp toward its joints
				var edge := float(mini(mini(ly, rh - 1 - ly), mini(lx, 127 - lx)))
				var tread := smoothstep(4.0, 30.0, edge)
				c = c.darkened(0.20 * (1.0 - tread)).lightened(0.055 * tread)
				if _hash(float(x / 2) + 9.0, float(y / 2)) > 0.985:
					c = c.darkened(0.22) # pits
				if ly < 2 or lx < 2:
					c = c.darkened(0.5)
				elif ly < 4 or lx < 4:
					c = c.darkened(0.16)
				img.set_pixel(x, y, c)
		return img
	)


## Chevron parquet for the Faculty Lounge.
## Contact wear on a wooden floor, drawn over the finished boards: pale scuffs where the grit under a
## heel has scratched the wax, and a few dull dark drag marks where furniture has been pushed about.
## Deterministic; wraps at the edges so the floor still tiles.
static func scuff_floor(img: Image, seed_value: float, count: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for i in range(count):
		var fi := float(i)
		var cx := _h(fi, seed_value) * float(w)
		var cy := _h(fi, seed_value + 1.0) * float(h)
		var drag := _h(fi, seed_value + 2.0) > 0.78
		# scuffs run mostly along the room, at a shallow angle to the boards
		var ang := (_h(fi, seed_value + 3.0) - 0.5) * (0.5 if not drag else 1.6)
		var ln := (10.0 + _h(fi, seed_value + 4.0) * 34.0) * float(w) / 512.0
		var amt := 0.12 + 0.16 * _h(fi, seed_value + 5.0)
		var steps := int(ln * 1.5)
		for t in range(steps):
			var f := float(t) / float(maxi(1, steps - 1))
			var px := posmod(int(cx + cos(ang) * ln * (f - 0.5)), w)
			var py := posmod(int(cy + sin(ang) * ln * (f - 0.5)), h)
			var fade := sin(f * PI) # strongest mid-stroke, feathered at both ends
			for dy in range(3 if drag else 2):
				var qy := posmod(py + dy, h)
				var c := img.get_pixel(px, qy)
				img.set_pixel(px, qy, c.darkened(amt * 1.4 * fade) if drag else c.lightened(amt * fade))


static func _h(a: float, b: float) -> float:
	var v: float = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


static func parquet() -> ImageTexture:
	return _cached("parquet", func() -> Image:
		# 512 (was 256): the same four chevron bands, each block now with fine grain along its length,
		# its own tone, soft dark joints and a waxed, slightly paler middle.
		var s := 512
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		var half := 128
		var ph := 32
		for y in range(s):
			for x in range(s):
				var band := x / half
				var lx := x % half
				var slope := lx if band % 2 == 0 else (half - 1 - lx)
				var vy := (y + slope) % s
				var plank := vy / ph
				var py := vy % ph
				var shade := _hash(float(plank * 13 + band * 5), 1.7)
				var grain_v := sin(float(lx) * 0.25 + float(vy) * 0.45 + shade * 8.0) * 0.5 + 0.5
				var fibre := _hash(float(lx / 9 + band * 31), float(vy) + shade * 40.0)
				var c := Color(0.30, 0.185, 0.10).lerp(Color(0.20, 0.115, 0.062), shade * 0.6 + grain_v * 0.14 + fibre * 0.10)
				var joint := float(mini(mini(py, ph - 1 - py), mini(lx, half - 1 - lx)))
				c = c.darkened(0.30 * (1.0 - smoothstep(0.0, 5.0, joint))).lightened(0.04 * smoothstep(5.0, 14.0, joint))
				if py == 0 or lx == 0:
					c = c.darkened(0.40)
				img.set_pixel(x, y, c)
		scuff_floor(img, 71.0, 150)
		return img
	)


## A Persian carpet drawn whole (never tiled): guard stripes, a main border of
## stepped lozenges, a field of small repeats and stepped medallions.
## `long` gives hall-runner proportions (20:3); otherwise a room carpet (10:7).
static func rug(key: String, field: Color, border: Color, accent: Color, cream: Color, long: bool = true) -> ImageTexture:
	return _cached("rug_" + key, func() -> Image:
		var w := 960 if long else 432
		var h := 144 if long else 304
		var hw := w / 2
		var hh := h / 2
		var dark := border.darkened(0.55)
		var fb := 26 # where the field begins
		# The design is symmetric both ways: work out one quarter, then mirror it.
		var quarter: Array[Color] = []
		quarter.resize(hw * hh)
		for y in range(hh):
			for x in range(hw):
				var edge := mini(x, y)
				var along := x if y <= x else y
				var c := field
				if edge < 2:
					c = dark
				elif edge < 5:
					c = cream if along % 4 < 2 else accent
				elif edge < 7:
					c = dark
				elif edge < 20:
					c = border
					var across := float(edge - 7)
					var lz := absf(float(along % 16) - 8.0) + absf(across - 6.0) * 1.3
					if lz < 2.4:
						c = accent
					elif lz < 5.0:
						c = cream
					elif lz < 6.6:
						c = accent
					elif along % 16 == 0 and absf(across - 6.0) < 1.5:
						c = cream
				elif edge < 22:
					c = dark
				elif edge < 25:
					c = accent if along % 6 < 3 else cream
				elif edge < fb:
					c = dark
				else:
					var cxd := float(hw - 1 - x) + 0.5
					var cyd := float(hh - 1 - y) + 0.5
					# field repeats: a lattice of small stepped flowers
					var cell := 12
					var fx := int(cxd) % cell
					var fy := int(cyd) % cell
					var odd := (int(cxd) / cell + int(cyd) / cell) % 2
					var d := absf(float(fx) - 5.5) + absf(float(fy) - 5.5)
					if odd == 0:
						if d < 1.2:
							c = cream.lerp(field, 0.25)
						elif d < 3.4:
							c = accent.lerp(field, 0.35)
					elif d < 1.2:
						c = border.lerp(field, 0.3)
					# stepped medallions
					var qx := floorf(cxd / 3.0) * 3.0
					var qy := floorf(cyd / 3.0) * 3.0
					var md := 9.0
					if long:
						var mx := absf(fposmod(qx + 80.0, 160.0) - 80.0)
						md = mx / 54.0 + qy / float(hh - fb - 5)
						var pd := (80.0 - mx) / 15.0 + qy / 15.0
						if pd < 0.55:
							c = cream
						elif pd < 1.0:
							c = accent
					else:
						md = qx / (float(hw) * 0.50) + qy / (float(hh) * 0.66)
						# corner spandrels echo a quarter of the medallion
						var sd := float(x - fb) / 62.0 + float(y - fb) / 62.0
						if sd < 0.86:
							c = border if sd > 0.30 else accent
							if sd > 0.52 and sd < 0.62:
								c = cream
						elif sd < 1.0:
							c = cream
					if md < 1.0:
						if md > 0.93:
							c = dark
						elif md > 0.84:
							c = cream
						elif md > 0.72:
							c = accent
						elif md > 0.56:
							c = border
						elif md > 0.50:
							c = cream
						elif md > 0.34:
							c = field.darkened(0.15)
						elif md > 0.26:
							c = accent
						elif md > 0.12:
							c = cream
						else:
							c = border
				quarter[y * hw + x] = c
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var qy2 := y if y < hh else h - 1 - y
			for x in range(w):
				var qx2 := x if x < hw else w - 1 - x
				var c2: Color = quarter[qy2 * hw + qx2]
				# wool: weave noise and a faint rib so nothing reads as flat ink
				var wv := (_hash(float(x), float(y)) - 0.5) * 0.05 + (0.010 if y % 2 == 0 else -0.010)
				# age: the pile is trodden thin and pale down the middle, and the borders and fringe hold the dirt
				var across := absf(float(y) - float(hh)) / float(hh)
				var tread := (1.0 - smoothstep(0.0, 0.55, across)) * (0.55 + 0.45 * sin(float(x) * 0.021 + 1.3) * sin(float(x) * 0.0063))
				var grey := c2.get_luminance()
				c2 = c2.lerp(Color(grey * 1.10 + 0.02, grey * 1.06 + 0.015, grey * 0.98 + 0.01), tread * 0.20)
				var rim := float(mini(mini(x, w - 1 - x), mini(y, h - 1 - y)))
				c2 = c2.darkened(0.16 * (1.0 - smoothstep(0.0, 7.0, rim)) * (0.6 + 0.4 * _hash(float(x / 5), float(y / 5))))
				img.set_pixel(x, y, Color(c2.r + wv, c2.g + wv, c2.b + wv))
		return img
	)


## Night sky over Arkham roofs behind leaded glass. `diamond` adds lancet-style diamond cames.
static func leaded_night(key: String, diamond: bool) -> ImageTexture:
	return _cached("leaded_" + key, func() -> Image:
		var w := 128
		var h := 256
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var c_top := Color(0.050, 0.075, 0.135)
		var c_hor := Color(0.170, 0.205, 0.275)
		var c_roof := Color(0.030, 0.038, 0.055)
		var c_lit := Color(0.98, 0.74, 0.36)
		for y in range(h):
			var v := float(y) / float(h)
			for x in range(w):
				var u := float(x) / float(w)
				var col := c_top.lerp(c_hor, clampf(v * 1.25, 0.0, 1.0))
				var cloud := sin(u * 7.0 + v * 5.0 + (2.0 if diamond else 0.0)) * cos(u * 4.0 - v * 6.0)
				if cloud > 0.2 and v < 0.62:
					col = col.lightened(0.05 + cloud * 0.05)
				var roof := 0.78 + sin(u * 11.0 + (1.3 if diamond else 0.0)) * 0.03
				if u > 0.10 and u < 0.48:
					roof = minf(roof, 0.66 + absf(u - 0.29) * 0.75)
				if u > 0.62 and u < 0.80:
					roof = minf(roof, 0.58 + absf(u - 0.71) * 1.2)
				if v > roof:
					col = c_roof
					for win in [Vector2(0.24, 0.84), Vector2(0.34, 0.84), Vector2(0.71, 0.78), Vector2(0.71, 0.90), Vector2(0.90, 0.92)]:
						if absf(u - win.x) < 0.028 and absf(v - win.y) < 0.020:
							col = c_lit
				# lead cames
				var lead := false
				if diamond:
					var a := fposmod(u * 4.0 + v * 8.0, 1.0)
					var b := fposmod(u * 4.0 - v * 8.0, 1.0)
					lead = a < 0.07 or b < 0.07
				else:
					lead = fposmod(u * 3.0, 1.0) < 0.05 or fposmod(v * 5.0, 1.0) < 0.025
				if lead:
					col = Color(0.035, 0.035, 0.04)
				img.set_pixel(x, y, col)
		return img
	)


## Transparent sheet of raindrops and their trails; scrolled down the glass.
static func rain_streaks() -> ImageTexture:
	return _cached("rain", func() -> Image:
		var w := 128
		var h := 256
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.8, 0.88, 1.0, 0.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 1931
		for i in range(46):
			var x := rng.randi_range(0, w - 1)
			var y0 := rng.randi_range(0, h - 1)
			var ln := rng.randi_range(14, 60)
			var a0 := rng.randf_range(0.20, 0.55)
			for j in range(ln):
				var yy := (y0 + j) % h
				var t := float(j) / float(ln)
				var xx := (x + int(sin(float(j) * 0.21 + float(i)) * 1.2) + w) % w
				var a := a0 * t * t
				img.set_pixel(xx, yy, Color(0.80, 0.88, 1.0, maxf(img.get_pixel(xx, yy).a, a)))
			# the bright bead at the bottom of the trail
			for dx in range(-1, 2):
				for dy in range(0, 3):
					var bx := (x + dx + w) % w
					var by := (y0 + ln + dy) % h
					img.set_pixel(bx, by, Color(0.90, 0.95, 1.0, a0 if dx == 0 else a0 * 0.5))
		return img
	)


## Handling wear for leather book spines (multiplied by the binding's colour, mapped in world
## space): rubbed pale along the joints, darker where fingers have left their grease.
static func leather_wear() -> ImageTexture:
	return _cached("leather_wear", func() -> Image:
		var n := FastNoiseLite.new()
		n.seed = 1907
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.fractal_octaves = 4
		n.frequency = 0.045
		var src := n.get_seamless_image(128, 128)
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var t := src.get_pixel(x, y).r
				var g := 0.86 + smoothstep(0.52, 0.80, t) * 0.26 - smoothstep(0.50, 0.22, t) * 0.16 + (_hash(float(x), float(y)) - 0.5) * 0.05
				img.set_pixel(x, y, Color(g, g * 0.99, g * 0.97))
		return img
	)


## Soft round falloff, white with alpha: contact shadows (tinted black) and lamp halos (tinted warm).
static func soft_blob() -> ImageTexture:
	return _cached("blob", func() -> Image:
		var s := 64
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			for x in range(s):
				var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 31.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * (3.0 - 2.0 * a)))
		return img
	)


## Shade that is full along its top edge and gone by its bottom edge: laid where a wall meets
## the floor, the ceiling or another wall, it gives the seam the depth a real corner has.
static func edge_fade() -> ImageTexture:
	return _cached("edge_fade", func() -> Image:
		var img := Image.create(4, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			var a := 1.0 - float(y) / 63.0
			for x in range(4):
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
		return img
	)


## A shaft of light: brightest where it comes in at the top, fading down its length and out to both sides.
static func light_shaft() -> ImageTexture:
	return _cached("light_shaft", func() -> Image:
		var w := 48
		var h := 96
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var v := float(y) / float(h - 1)
			for x in range(w):
				var u := absf(float(x) / float(w - 1) - 0.5) * 2.0
				var side := clampf(1.0 - u, 0.0, 1.0)
				var streak := 0.82 + 0.18 * sin(float(x) * 1.7)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, side * side * (3.0 - 2.0 * side) * pow(1.0 - v, 1.4) * streak))
		return img
	)


## A single tongue of flame.
static func flame() -> ImageTexture:
	return _cached("flame", func() -> Image:
		var w := 48
		var h := 96
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var v := 1.0 - float(y) / float(h - 1)
			for x in range(w):
				var u := (float(x) - float(w - 1) * 0.5) / (float(w) * 0.5)
				var width := sin(clampf(v, 0.0, 1.0) * PI) * (1.0 - v * 0.55) * 0.9 + 0.04
				var d := absf(u + sin(v * 5.0) * 0.12 * v) / maxf(width, 0.001)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * clampf(1.2 - v, 0.0, 1.0)
				var col := Color(1.0, 0.36, 0.06).lerp(Color(1.0, 0.86, 0.42), clampf(a * 1.4 - v * 0.5, 0.0, 1.0))
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
		return img
	)


## Painted bust portrait. variant picks the sitter's colouring and background.
static func portrait(variant: int) -> ImageTexture:
	return WallArt.portrait(variant)


## Sepia terrestrial map for the floor globe (equirectangular).
static func globe_map() -> ImageTexture:
	return _cached("globe", func() -> Image:
		var w := 256
		var h := 128
		var n := FastNoiseLite.new()
		n.seed = 1492
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.fractal_octaves = 4
		n.frequency = 1.2
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var lat := (float(y) / float(h) - 0.5) * PI
			for x in range(w):
				var lon := float(x) / float(w) * TAU
				var p := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
				var e := n.get_noise_3d(p.x, p.y, p.z)
				var c := Color(0.45, 0.55, 0.50).lerp(Color(0.36, 0.46, 0.44), clampf(-e * 2.0, 0.0, 1.0))
				if e > 0.05:
					c = Color(0.74, 0.64, 0.44).lerp(Color(0.58, 0.47, 0.30), clampf((e - 0.05) * 3.0, 0.0, 1.0))
				elif e > 0.03:
					c = Color(0.30, 0.26, 0.20)
				if absf(lat) > 1.25:
					c = Color(0.86, 0.84, 0.78)
				if x % 32 == 0 or y % 21 == 0:
					c = c.darkened(0.18)
				img.set_pixel(x, y, c)
		return img
	)


## A sheet of close-set print or handwriting. `headline` adds a masthead and columns.
static func printed_page(key: String, headline: bool) -> ImageTexture:
	return _cached("page_" + key, func() -> Image:
		var w := 96
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var paper := Color(0.83, 0.78, 0.64)
		var ink := Color(0.16, 0.13, 0.10)
		for y in range(h):
			for x in range(w):
				var c := paper.darkened(_hash(float(x), float(y)) * 0.06)
				var m := 7
				if x > m and x < w - m and y > m and y < h - m:
					if headline and y < 26:
						if y > 10 and y < 21 and (x / 3) % 2 == 0:
							c = ink
						elif y == 24:
							c = ink
					else:
						var col_gap := headline and (x % 28) > 25
						var line := (y % 4) < 2
						var word := _hash(float(x / 3), float(y / 4)) > 0.24
						if line and word and not col_gap:
							c = paper.lerp(ink, 0.72)
				img.set_pixel(x, y, c)
		return img
	)


## Soft circular Gaussian dust mote texture (zero hard square edges).
static func soft_mote() -> ImageTexture:
	return _cached("soft_mote", func() -> Image:
		var s := 64
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		var half := float(s - 1) * 0.5
		for y in range(s):
			for x in range(s):
				var dx := (float(x) - half) / half
				var dy := (float(y) - half) / half
				var r2 := dx * dx + dy * dy
				var a := clampf(exp(-r2 * 5.2) * (1.0 - smoothstep(0.65, 1.0, sqrt(r2))), 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		return img
	)


## Quiet, deep heirloom Persian rug texture for Detective RPG Study so Dyer stands out first.
static func rpg_study_rug(key: String, long_runner: bool = true) -> ImageTexture:
	return _cached("rpg_rug_" + key, func() -> Image:
		var base := Color(0.115, 0.032, 0.030) if long_runner else Color(0.030, 0.040, 0.068)
		var border := Color(0.032, 0.040, 0.070) if long_runner else Color(0.105, 0.032, 0.030)
		var gold := Color(0.185, 0.135, 0.070)
		var cream := Color(0.220, 0.180, 0.130)
		var src_tex := rug("rpg_src_" + key, base, border, gold, cream, long_runner)
		var img := src_tex.get_image()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		var w := img.get_width()
		var h := img.get_height()
		for y in range(h):
			for x in range(w):
				var c := img.get_pixel(x, y)
				# Subtle vintage wear darkening toward edges and deep pile softening
				var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				c = c.lerp(Color(lum * 0.85, lum * 0.78, lum * 0.70), 0.22)
				img.set_pixel(x, y, Color(c.r * 0.88, c.g * 0.84, c.b * 0.82, 1.0))
		return img
	)


## Subtle animated rain-streaked glass shadow pattern cast onto the Study floor beneath the window.
static func rain_floor_shadow() -> ImageTexture:
	return _cached("rain_floor_shadow", func() -> Image:
		var s := 128
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var streak := 0.0
				for i in range(14):
					var rx := _hash(float(i), 17.3)
					var ry := _hash(float(i), 43.1)
					var du := absf(u - rx)
					du = minf(du, 1.0 - du)
					var dv := fposmod(v - ry, 1.0)
					if du < 0.022 and dv < 0.34:
						var fade := (1.0 - du / 0.022) * sin(clampf(dv / 0.34, 0.0, 1.0) * PI)
						streak = maxf(streak, fade)
				# Soft dark rain droplets + subtle window mullion tint
				var a := clampf(streak * 0.42, 0.0, 0.48)
				img.set_pixel(x, y, Color(0.02, 0.04, 0.09, a))
		return img
	)


## Dim, serious 19th-century chiaroscuro oil painting of a former Miskatonic dean for the Faculty Lounge.
## Painterly Rembrandt side-lighting, deeply shadowed brow/eyes (no cartoon whites), aged oil varnish & brush grain.
static func dean_oil_portrait() -> ImageTexture:
	return _cached("dean_oil_portrait_v1", func() -> Image:
		var w := 192
		var h := 264
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var bg_n := FastNoiseLite.new()
		bg_n.seed = 1887
		bg_n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		bg_n.fractal_octaves = 4
		bg_n.frequency = 0.028
		var brush := bg_n.get_seamless_image(128, 128)

		for y in range(h):
			var v := float(y) / float(h - 1) # 0 top .. 1 bottom
			for x in range(w):
				var u := float(x) / float(w - 1) # 0 left .. 1 right
				var du := u - 0.50
				var bn := brush.get_pixel((x * 2) % 128, (y * 2) % 128).r
				var canvas_weave := (sin(float(x) * 1.55) * sin(float(y) * 1.55)) * 0.012
				var stroke := (bn - 0.5) * 0.06 + (_hash(float(x), float(y)) - 0.5) * 0.022

				# Dim umber/olive oil-painted studio backdrop with warm glow softly behind head
				var head_glow := exp(-((du + 0.03) * (du + 0.03) * 10.0 + (v - 0.34) * (v - 0.34) * 9.0))
				var col := Color(0.055, 0.044, 0.034).lerp(Color(0.165, 0.125, 0.082), head_glow * 0.72)

				# Rembrandt key-light direction: warm lamp from upper-left, deep umber shadow on right side
				var key_bias := clampf(0.62 - du * 2.15, 0.08, 1.0)

				# Dark heavy academic robes & broad shoulders (v = 0.56 .. 1.0)
				if v > 0.54:
					var sh_w := 0.14 + smoothstep(0.54, 0.80, v) * 0.33
					if absf(du) < sh_w:
						var fold := 0.5 + 0.5 * sin(du * 34.0 + v * 6.0)
						var robe := Color(0.038, 0.034, 0.032).lerp(Color(0.088, 0.074, 0.060), fold * key_bias * 0.55)
						# Subtle burgundy velvet dean's hood trim over shoulders
						var trim_d := absf(absf(du) - (0.065 + (v - 0.56) * 0.24))
						if v > 0.58 and v < 0.94 and trim_d < 0.032:
							var trim_f := 1.0 - trim_d / 0.032
							robe = robe.lerp(Color(0.20, 0.065, 0.055) * (0.45 + 0.55 * key_bias), trim_f * 0.78)
						# Dim ivory clerical/wing collar & dark silk cravat at throat
						if v > 0.54 and v < 0.69 and absf(du) < 0.075 - (v - 0.54) * 0.32:
							var collar := Color(0.42, 0.37, 0.29) * (0.48 + 0.52 * key_bias)
							if absf(du) < 0.022 and v > 0.59:
								collar = Color(0.05, 0.045, 0.042)
							robe = collar
						col = robe

				# Neck (deeply shaded under beard & jaw)
				if v > 0.48 and v < 0.60 and absf(du) < 0.068:
					col = Color(0.16, 0.11, 0.078) * (0.45 + 0.55 * key_bias)

				# Sculpted elderly head oval (slightly narrow, serious aristocratic proportions)
				var fx := (u - 0.495) / 0.145
				var fy := (v - 0.355) / 0.175
				var fdist := sqrt(fx * fx + fy * fy)
				if fdist < 1.0:
					# Taper jaw slightly below cheekbones
					var jaw_narrow := 1.0 - maxf(0.0, fy) * 0.16
					var fdist_j := sqrt((fx / jaw_narrow) * (fx / jaw_narrow) + fy * fy)
					if fdist_j < 1.0:
						# Soft 3D spherical shading (warm ochre-sienna highlight on left brow/cheek, deep umber right)
						var nx := clampf(fx * 0.85, -1.0, 1.0)
						var ny := clampf(fy * 0.75, -1.0, 1.0)
						var nz := sqrt(maxf(0.04, 1.0 - nx * nx - ny * ny))
						var nrm := Vector3(nx, ny, nz).normalized()
						var ldir := Vector3(-0.56, -0.34, 0.75).normalized()
						var diff := clampf(nrm.dot(ldir), 0.0, 1.0)
						var skin_lit := Color(0.42, 0.29, 0.20)
						var skin_shd := Color(0.09, 0.055, 0.036)
						var face_c := skin_shd.lerp(skin_lit, pow(diff, 0.95))
						# Subtle warm cheek/nose ridge & forehead age lines
						var nose_ridge := exp(-((fx + 0.03) * (fx + 0.03) * 32.0 + (fy - 0.06) * (fy - 0.06) * 9.0))
						face_c = face_c.lerp(Color(0.47, 0.33, 0.22), nose_ridge * 0.22 * diff)
						# Deeply shadowed eye sockets (serious painted shadows — NO white cartoon circles!)
						for ex: float in [-0.34, 0.30]:
							var edx: float = (fx - ex) / 0.25
							var edy: float = (fy + 0.10) / 0.16
							var ed: float = edx * edx + edy * edy
							if ed < 1.0:
								var sock: float = (1.0 - ed) * (1.0 - ed)
								face_c = face_c.lerp(Color(0.060, 0.038, 0.026), sock * 0.86)
							# Heavy gray-silver brow ridge above each socket
							var bdx: float = (fx - ex) / 0.26
							var bdy: float = (fy + 0.24) / 0.065
							if bdx * bdx + bdy * bdy < 1.0:
								face_c = face_c.lerp(Color(0.22, 0.19, 0.16) * (0.45 + 0.55 * key_bias), 0.65)
							# Tiny understated dark iris glint buried inside the shadow
							var idx: float = (fx - ex) / 0.070
							var idy: float = (fy + 0.09) / 0.050
							if idx * idx + idy * idy < 1.0:
								face_c = Color(0.038, 0.026, 0.018)
						# Subtle nose underside shadow & stern mouth shadow
						var ns_d := ((fx - 0.0) / 0.18) ** 2 + ((fy - 0.22) / 0.07) ** 2
						if ns_d < 1.0:
							face_c = face_c.darkened(0.35 * (1.0 - ns_d))
						var m_d := ((fx - 0.0) / 0.24) ** 2 + ((fy - 0.42) / 0.045) ** 2
						if m_d < 1.0:
							face_c = face_c.darkened(0.45 * (1.0 - m_d))
						# Feathered oil edge into background
						var edge_a := smoothstep(1.0, 0.84, fdist_j)
						col = col.lerp(face_c, edge_a)

				# Full 19th-century silver-gray beard & moustache framing the lower jaw
				var bx := (u - 0.495) / 0.140
				var by := (v - 0.475) / 0.125
				var bdist := sqrt(bx * bx + by * by)
				if bdist < 1.0 and v > 0.395:
					var hair_tex := 0.5 + 0.5 * sin(u * 140.0 + bn * 8.0)
					var beard_c := Color(0.11, 0.095, 0.080).lerp(Color(0.34, 0.30, 0.25), (0.30 + 0.70 * key_bias) * (0.65 + 0.35 * hair_tex))
					var b_alpha := smoothstep(1.0, 0.65, bdist) * smoothstep(0.395, 0.43, v)
					# Leave subtle dark mouth cleft through moustache
					var cleft := exp(-((u - 0.495) * (u - 0.495) * 420.0 + (v - 0.428) * (v - 0.428) * 3200.0))
					beard_c = beard_c.darkened(cleft * 0.65)
					col = col.lerp(beard_c, b_alpha * 0.90)

				# Receding silver-gray hair at temples and crown
				var hx := (u - 0.495) / 0.158
				var hy := (v - 0.255) / 0.115
				var hdist := sqrt(hx * hx + hy * hy)
				if hdist < 1.0 and v < 0.365:
					var temple_cut := smoothstep(0.365, 0.29, v)
					var forehead_open := smoothstep(0.06, 0.13, absf(u - 0.495)) if v > 0.235 else 1.0
					var h_alpha := smoothstep(1.0, 0.70, hdist) * temple_cut * clampf(forehead_open + smoothstep(0.245, 0.20, v), 0.0, 1.0)
					var hair_c := Color(0.12, 0.105, 0.092).lerp(Color(0.33, 0.29, 0.24), (0.28 + 0.72 * key_bias))
					col = col.lerp(hair_c, h_alpha * 0.85)

				# Aged oil painting dark vignette + subtle craquelure varnish tone
				var vig := clampf(1.0 - (du * du * 2.4 + (v - 0.48) * (v - 0.48) * 1.9), 0.24, 1.0)
				col = Color(
					clampf((col.r + stroke + canvas_weave) * vig * 0.84, 0.0, 1.0),
					clampf((col.g + stroke * 0.92 + canvas_weave) * vig * 0.78, 0.0, 1.0),
					clampf((col.b + stroke * 0.80 + canvas_weave) * vig * 0.68, 0.0, 1.0),
					1.0
				)
				img.set_pixel(x, y, col)
		return img
	)


