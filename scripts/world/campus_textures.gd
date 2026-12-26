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
		var s := 128
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var ring := sin(TAU * (v * 11.0 + 0.30 * sin(TAU * u * 2.0) + 0.16 * sin(TAU * (u * 5.0 + v * 3.0))))
				var fine := sin(TAU * (v * 47.0 + 0.5 * sin(TAU * u * 3.0)))
				var g := 0.84 + ring * 0.10 + fine * 0.035 + (_hash(float(x), float(y)) - 0.5) * 0.05
				g = clampf(g, 0.0, 1.0)
				img.set_pixel(x, y, Color(g, g * 0.985, g * 0.97))
		return img
	)


## Roughness to go with grain(): the dense late wood of each ring takes the polish, the open early
## wood between stays duller, so a lamp's sheen breaks along the grain instead of lying flat.
static func grain_rough() -> ImageTexture:
	return _cached("grain_rough", func() -> Image:
		var s := 128
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var ring := sin(TAU * (v * 11.0 + 0.30 * sin(TAU * u * 2.0) + 0.16 * sin(TAU * (u * 5.0 + v * 3.0))))
				var r := clampf(0.84 - ring * 0.14 + (_hash(float(x), float(y)) - 0.5) * 0.04, 0.0, 1.0)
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
		var s := 128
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
				var paper := (_hash(float(x), float(y)) - 0.5) * 0.035
				img.set_pixel(x, y, Color(col.r + paper, col.g + paper, col.b + paper))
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
				if ly < 2 or lx < 2:
					c = c.darkened(0.5)
				elif ly < 4 or lx < 4:
					c = c.darkened(0.16)
				img.set_pixel(x, y, c)
		return img
	)


## Chevron parquet for the Faculty Lounge.
static func parquet() -> ImageTexture:
	return _cached("parquet", func() -> Image:
		var s := 256
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		var half := 64
		var ph := 16
		for y in range(s):
			for x in range(s):
				var band := x / half
				var lx := x % half
				var slope := lx if band % 2 == 0 else (half - 1 - lx)
				var vy := (y + slope) % s
				var plank := vy / ph
				var shade := _hash(float(plank * 13 + band * 5), 1.7)
				var grain_v := sin(float(lx) * 0.5 + float(vy) * 0.9 + shade * 8.0) * 0.5 + 0.5
				var c := Color(0.30, 0.185, 0.10).lerp(Color(0.20, 0.115, 0.062), shade * 0.6 + grain_v * 0.18)
				if vy % ph == 0 or lx == 0:
					c = c.darkened(0.45)
				img.set_pixel(x, y, c)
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
