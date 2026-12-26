class_name WallArt
extends RefCounted
## Pictures that hang on the campus walls and lie pinned to its noticeboard, drawn in code:
## the Antarctic expedition map, the map of Arkham and the Miskatonic valley, oil portraits
## of past faculty, lithograph plates of strata and fossils, the Arkham Advertiser, a
## Western Union telegram and a sepia expedition photograph.
##
## Every picture is drawn at the shape of the quad it hangs on and is meant to be mapped
## 1:1 onto a QuadMesh, edge to edge.

const PAPER := Color(0.83, 0.75, 0.58)
const PAPER_EDGE := Color(0.60, 0.48, 0.32)
const INK := Color(0.20, 0.14, 0.09)
const RED := Color(0.62, 0.15, 0.11)
const SEA_WASH := Color(0.56, 0.62, 0.57)
const LAND_WASH := Color(0.80, 0.70, 0.50)

static var _cache: Dictionary = {}


static func _cached(key: String, builder: Callable) -> ImageTexture:
	if not _cache.has(key):
		var img: Image = builder.call()
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func _hash(a: float, b: float) -> float:
	var v := sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floorf(v)


# ----------------------------------------------------------------------------
# Drawing helpers
# ----------------------------------------------------------------------------

static func _rect(img: Image, x: float, y: float, w: float, h: float, col: Color) -> void:
	var r := Rect2i(int(round(x)), int(round(y)), maxi(1, int(round(w))), maxi(1, int(round(h)))).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, col)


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
	var xs := PackedFloat32Array()
	for y in range(maxi(0, int(floor(lo))), mini(img.get_height() - 1, int(ceil(hi))) + 1):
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
	var nrm := Vector2(-d.y, d.x).normalized() * maxf(0.55, width * 0.5)
	_poly(img, PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm]), col)


## A line of dashes.
static func _dashes(img: Image, a: Vector2, b: Vector2, width: float, col: Color, dash: float = 7.0, gap: float = 5.0) -> void:
	var total := a.distance_to(b)
	var dir := (b - a) / maxf(0.001, total)
	var at := 0.0
	while at < total:
		_line(img, a + dir * at, a + dir * minf(total, at + dash), width, col)
		at += dash + gap


static func _ring(img: Image, c: Vector2, r: float, width: float, col: Color, sides: int = 48, from_deg: float = 0.0, to_deg: float = 360.0) -> void:
	var steps := maxi(4, int(float(sides) * (to_deg - from_deg) / 360.0))
	for i in range(steps):
		var a0 := deg_to_rad(from_deg + (to_deg - from_deg) * float(i) / float(steps))
		var a1 := deg_to_rad(from_deg + (to_deg - from_deg) * float(i + 1) / float(steps))
		_line(img, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r, width, col)


static func _disc(img: Image, c: Vector2, r: float, col: Color, sides: int = 18) -> void:
	var pts := PackedVector2Array()
	for i in range(sides):
		var a := TAU * float(i) / float(sides)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	_poly(img, pts, col)


## Aged paper: mottled, darker toward the edges, foxed with brown spots, creased where it was folded.
static func _parchment(w: int, h: int, seed_value: int, base: Color = PAPER, edge: Color = PAPER_EDGE) -> Image:
	var sw := maxi(8, w / 4)
	var sh := maxi(8, h / 4)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var small := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	for y in range(sh):
		var v := float(y) / float(sh - 1)
		for x in range(sw):
			var u := float(x) / float(sw - 1)
			var rim := clampf(maxf(absf(u - 0.5), absf(v - 0.5)) * 2.0, 0.0, 1.0)
			var c := base.lerp(edge, pow(rim, 3.5) * 0.75)
			var mottle := noise.get_noise_2d(float(x), float(y)) * 0.055
			var fox := noise.get_noise_2d(float(x) * 3.1 + 40.0, float(y) * 3.1 - 17.0)
			if fox > 0.52:
				c = c.lerp(Color(0.50, 0.33, 0.17), (fox - 0.52) * 1.6)
			small.set_pixel(x, y, Color(c.r + mottle, c.g + mottle, c.b + mottle * 0.8, 1.0))
	small.resize(w, h, Image.INTERPOLATE_BILINEAR)
	# two old folds
	for fx in [0.335, 0.668]:
		var px := int(float(w) * float(fx))
		for y in range(h):
			small.set_pixel(px, y, small.get_pixel(px, y).darkened(0.10))
			small.set_pixel(px + 1, y, small.get_pixel(px + 1, y).lightened(0.05))
	return small


## The engraved border every map sheet has: a heavy line, a fine line, and a graduated scale between.
static func _neatline(img: Image, inset: float, ink: Color) -> void:
	var w := float(img.get_width())
	var h := float(img.get_height())
	for k in [[inset, 2.0], [inset + 9.0, 1.0]]:
		var o: float = k[0]
		var t: float = k[1]
		_rect(img, o, o, w - 2.0 * o, t, ink)
		_rect(img, o, h - o - t, w - 2.0 * o, t, ink)
		_rect(img, o, o, t, h - 2.0 * o, ink)
		_rect(img, w - o - t, o, t, h - 2.0 * o, ink)
	var seg := 14.0
	var i := 0
	var x := inset + 2.0
	while x < w - inset - seg:
		if i % 2 == 0:
			_rect(img, x, inset + 3.0, seg, 4.0, ink)
			_rect(img, x, h - inset - 7.0, seg, 4.0, ink)
		x += seg
		i += 1
	i = 0
	var y := inset + 2.0
	while y < h - inset - seg:
		if i % 2 == 0:
			_rect(img, inset + 3.0, y, 4.0, seg, ink)
			_rect(img, w - inset - 7.0, y, 4.0, seg, ink)
		y += seg
		i += 1


## Eight-point compass rose with a red north point.
static func _compass_rose(img: Image, c: Vector2, r: float, ink: Color, paper: Color) -> void:
	_ring(img, c, r * 1.02, 1.2, ink)
	_ring(img, c, r * 0.80, 0.9, ink)
	for i in range(32):
		var a := TAU * float(i) / 32.0
		_line(img, c + Vector2(cos(a), sin(a)) * r * 0.80, c + Vector2(cos(a), sin(a)) * r * (0.92 if i % 4 else 1.02), 0.9, ink)
	for i in range(8):
		var a := TAU * float(i) / 8.0 - PI * 0.5
		var long := i % 2 == 0
		var tip := c + Vector2(cos(a), sin(a)) * r * (0.98 if long else 0.58)
		var half := r * (0.15 if long else 0.11)
		var left := c + Vector2(cos(a - PI * 0.5), sin(a - PI * 0.5)) * half
		var right := c + Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5)) * half
		# each point is half dark and half light, as engravers shade them
		_poly(img, PackedVector2Array([c, left, tip]), RED if i == 0 else ink)
		_poly(img, PackedVector2Array([c, tip, right]), paper)
		_line(img, left, tip, 0.9, ink)
		_line(img, tip, right, 0.9, ink)
	_disc(img, c, r * 0.07, ink, 10)


## Rows of dashes standing in for engraved lettering: a heavy title and lighter lines under it.
static func _lettering(img: Image, x: float, y: float, w: float, rows: int, ink: Color, seed_value: float, title: bool = true) -> void:
	var ry := y
	for r in range(rows):
		var big := title and r == 0
		var lh := 5.0 if big else 2.0
		var cx := x + (0.0 if big else w * 0.06)
		var end := x + w * (1.0 if big else 0.94 - 0.12 * _hash(float(r), seed_value))
		var k := 0
		while cx < end:
			var word := (9.0 if big else 5.0) + _hash(float(k), seed_value + float(r)) * (16.0 if big else 13.0)
			_rect(img, cx, ry, minf(word, end - cx), lh, ink)
			cx += word + (5.0 if big else 3.0)
			k += 1
		ry += lh + (6.0 if big else 4.0)


# ----------------------------------------------------------------------------
# Maps
# ----------------------------------------------------------------------------

## Radius of the Antarctic coast at bearing `a` (radians), as a share of the 60-degree circle.
static func antarctic_coast(a: float) -> float:
	var r := 0.60 * (1.0 + 0.085 * sin(2.0 * a + 0.5) + 0.05 * sin(3.0 * a + 1.1) + 0.03 * sin(7.0 * a + 1.0) + 0.018 * sin(13.0 * a))
	var ross := wrapf(a - 1.95, -PI, PI) # the Ross Sea, toward the bottom of the sheet
	r *= 1.0 - 0.34 * exp(-pow(ross / 0.24, 2.0))
	var weddell := wrapf(a + 1.20, -PI, PI) # the Weddell Sea, opposite
	r *= 1.0 - 0.28 * exp(-pow(weddell / 0.26, 2.0))
	var peninsula := wrapf(a + 1.78, -PI, PI) # the long finger pointing at South America
	r *= 1.0 + 0.60 * exp(-pow(peninsula / 0.085, 2.0))
	return r


## The Miskatonic expedition's chart of Antarctica: a polar sheet with its graticule, hachured
## coast, the ranges in hatching, a compass rose, the route south in red, and a title cartouche.
static func antarctica_map(aspect: float) -> ImageTexture:
	return _cached("antarctica_%d" % int(round(aspect * 100.0)), func() -> Image:
		var h := 544
		var w := int(round(float(h) * aspect))
		var img := _parchment(w, h, 1931)
		var faint := PAPER.lerp(INK, 0.30)
		var pole := Vector2(float(w) * 0.57, float(h) * 0.50)
		var r60 := float(h) * 0.47 # radius of the 60th parallel

		# sea wash, laid inside the 60th parallel so the sheet's margin stays bare paper
		for y in range(h):
			for x in range(w):
				var d := Vector2(float(x), float(y)).distance_to(pole) / r60
				if d < 1.0:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(SEA_WASH, 0.60))

		# the continent
		var coast := PackedVector2Array()
		for i in range(240):
			var a := TAU * float(i) / 240.0
			coast.append(pole + Vector2(cos(a), sin(a)) * antarctic_coast(a) * r60)
		_poly(img, coast, LAND_WASH)
		# land keeps a little of the paper's mottle: stipple the interior
		for i in range(1400):
			var a := _hash(float(i), 3.0) * TAU
			var rr := sqrt(_hash(float(i), 9.0)) * antarctic_coast(a) * r60 * 0.94
			var p := pole + Vector2(cos(a), sin(a)) * rr
			_rect(img, p.x, p.y, 1.0, 1.0, LAND_WASH.darkened(0.10 + 0.10 * _hash(float(i), 5.0)))

		# graticule: parallels every ten degrees, meridians every thirty
		for lat in [80.0, 70.0, 60.0]:
			_ring(img, pole, r60 * (90.0 - float(lat)) / 30.0, 0.9 if float(lat) > 60.0 else 1.4, faint, 96)
		for m in range(12):
			var a := TAU * float(m) / 12.0
			_line(img, pole + Vector2(cos(a), sin(a)) * r60 * 0.05, pole + Vector2(cos(a), sin(a)) * r60, 0.8, faint)

		# coastline, with hachures raying out to seaward
		for i in range(coast.size()):
			_line(img, coast[i], coast[(i + 1) % coast.size()], 1.8, INK)
		for i in range(0, coast.size(), 2):
			var out := (coast[i] - pole).normalized()
			_line(img, coast[i] + out * 2.5, coast[i] + out * (7.0 + 5.0 * _hash(float(i), 1.0)), 0.8, faint)
		# the front of the Ross Ice Barrier, dashed across the mouth of the bay
		_dashes(img, pole + Vector2(cos(1.70), sin(1.70)) * r60 * 0.50, pole + Vector2(cos(2.20), sin(2.20)) * r60 * 0.50, 1.0, INK, 5.0, 4.0)

		# the great range across the continent, in hatched peaks
		for i in range(15):
			var t := float(i) / 14.0
			var a := lerpf(2.15, -0.95, t)
			var p := pole + Vector2(cos(a), sin(a)) * r60 * (0.36 - 0.20 * sin(t * PI))
			var s := 5.0 + 3.0 * _hash(float(i), 2.0)
			_line(img, p + Vector2(-s, s * 0.7), p + Vector2(0.0, -s), 1.2, INK)
			_line(img, p + Vector2(0.0, -s), p + Vector2(s, s * 0.7), 1.2, INK)
			_line(img, p + Vector2(0.0, -s), p + Vector2(s * 0.25, s * 0.7), 0.8, faint)
			_line(img, p + Vector2(s * 0.35, -s * 0.45), p + Vector2(s * 0.62, s * 0.7), 0.8, faint)
		# and beyond it, unsurveyed, a higher range inked solid black
		var mad := pole + Vector2(cos(0.55), sin(0.55)) * r60 * 0.30
		for i in range(7):
			var bx := mad.x + (float(i) - 3.0) * 9.0
			var bh := 15.0 + 10.0 * _hash(float(i), 6.0)
			_poly(img, PackedVector2Array([Vector2(bx - 7.0, mad.y + 7.0), Vector2(bx, mad.y + 7.0 - bh), Vector2(bx + 7.0, mad.y + 7.0)]), INK)
		_line(img, Vector2(mad.x - 30.0, mad.y + 8.0), Vector2(mad.x + 30.0, mad.y + 8.0), 1.0, INK)

		# the route: ship to Ross Island, sledge and aeroplane to Lake's camp, then to the range
		var ross_island := pole + Vector2(cos(1.95), sin(1.95)) * r60 * 0.47
		var camp := pole + Vector2(cos(1.20), sin(1.20)) * r60 * 0.33
		_dashes(img, Vector2(pole.x - r60 * 0.10, float(h) - 26.0), ross_island, 1.8, RED)
		_dashes(img, ross_island, camp, 1.8, RED)
		_dashes(img, camp, mad + Vector2(-4.0, 10.0), 1.8, RED)
		_disc(img, ross_island, 4.0, RED, 10)
		_poly(img, PackedVector2Array([camp + Vector2(-6.0, 5.0), camp + Vector2(0.0, -6.0), camp + Vector2(6.0, 5.0)]), RED)
		# a five-pointed mark where Lake found his specimens
		var star := PackedVector2Array()
		var find := mad + Vector2(-44.0, -18.0)
		for i in range(10):
			var a := TAU * float(i) / 10.0 - PI * 0.5
			star.append(find + Vector2(cos(a), sin(a)) * (7.0 if i % 2 == 0 else 2.8))
		_poly(img, star, RED)
		_disc(img, pole, 3.0, INK, 8)
		_ring(img, pole, 6.0, 1.0, INK, 16)

		_compass_rose(img, Vector2(float(w) * 0.135, float(h) * 0.74), float(h) * 0.105, INK, PAPER)

		# title cartouche: a ruled panel with engraved lettering and a scale of miles
		var cw := float(w) * 0.235
		var ch := float(h) * 0.235
		var cx := float(w) * 0.045
		var cy := float(h) * 0.075
		_rect(img, cx, cy, cw, ch, PAPER.lightened(0.05))
		for o in [0.0, 4.0]:
			var of := float(o)
			_rect(img, cx + of, cy + of, cw - 2.0 * of, 1.0 if of > 0.0 else 2.0, INK)
			_rect(img, cx + of, cy + ch - of - 1.0, cw - 2.0 * of, 1.0 if of > 0.0 else 2.0, INK)
			_rect(img, cx + of, cy + of, 1.0 if of > 0.0 else 2.0, ch - 2.0 * of, INK)
			_rect(img, cx + cw - of - 1.0, cy + of, 1.0 if of > 0.0 else 2.0, ch - 2.0 * of, INK)
		_lettering(img, cx + 14.0, cy + 16.0, cw - 28.0, 6, INK, 4.0)
		for sgi in range(6):
			_rect(img, cx + 14.0 + float(sgi) * (cw - 28.0) / 6.0, cy + ch - 20.0, (cw - 28.0) / 6.0, 4.0, INK if sgi % 2 == 0 else PAPER.lightened(0.1))
		_rect(img, cx + 14.0, cy + ch - 21.0, cw - 28.0, 1.0, INK)
		_rect(img, cx + 14.0, cy + ch - 16.0, cw - 28.0, 1.0, INK)

		_neatline(img, 10.0, INK)
		return img
	)


## Arkham and the Miskatonic valley: the river and its estuary, the street grid, the college
## quadrangle ringed in red, the railway, and the roads out toward Innsmouth and Dunwich.
static func arkham_valley_map(aspect: float) -> ImageTexture:
	return _cached("arkham_valley_%d" % int(round(aspect * 100.0)), func() -> Image:
		var h := 368
		var w := int(round(float(h) * aspect))
		var fw := float(w)
		var fh := float(h)
		var img := _parchment(w, h, 77)
		var faint := PAPER.lerp(INK, 0.32)

		# the river, widening east into its estuary and the sea
		var north := PackedVector2Array()
		var south := PackedVector2Array()
		for i in range(41):
			var t := float(i) / 40.0
			var mid := fh * (0.52 + 0.10 * sin(t * 7.0 + 0.6) - 0.06 * t)
			var half := fh * (0.022 + 0.11 * pow(t, 3.0))
			north.append(Vector2(t * fw, mid - half))
			south.append(Vector2(t * fw, mid + half))
		var water := north.duplicate()
		for i in range(south.size() - 1, -1, -1):
			water.append(south[i])
		_poly(img, water, SEA_WASH)
		for i in range(north.size() - 1):
			_line(img, north[i], north[i + 1], 1.4, INK)
			_line(img, south[i], south[i + 1], 1.4, INK)
		# engraver's water lines following the banks
		for i in range(20, north.size() - 1):
			var inset := (south[i].y - north[i].y) * 0.22
			_line(img, north[i] + Vector2(0.0, inset), north[i + 1] + Vector2(0.0, inset), 0.8, faint)
			_line(img, south[i] - Vector2(0.0, inset), south[i + 1] - Vector2(0.0, inset), 0.8, faint)

		# the town: blocks of a street grid on both banks, skewed to the river
		for gx in range(9):
			for gy in range(6):
				var bx := fw * 0.30 + float(gx) * fw * 0.046 + float(gy) * 3.0
				var by := fh * 0.20 + float(gy) * fh * 0.098
				var ti := clampi(int(bx / fw * 40.0), 0, 39)
				if by + fh * 0.07 > north[ti].y - 5.0 and by < south[ti].y + 5.0:
					continue # the river runs here
				if _hash(float(gx), float(gy)) < 0.14:
					continue # a green or a burying ground
				_rect(img, bx, by, fw * 0.034, fh * 0.068, PAPER.lerp(INK, 0.42))
		for bi in [0.38, 0.47, 0.56]: # three bridges
			var ti := int(float(bi) * 40.0)
			_line(img, north[ti] + Vector2(0.0, -4.0), south[ti] + Vector2(0.0, 4.0), 3.0, INK)

		# the college quadrangle, ringed in red
		var q := Rect2(fw * 0.325, fh * 0.20, fw * 0.105, fh * 0.165)
		_rect(img, q.position.x, q.position.y, q.size.x, q.size.y, PAPER.lightened(0.04))
		for b in [Rect2(0.04, 0.06, 0.34, 0.22), Rect2(0.58, 0.06, 0.36, 0.30), Rect2(0.04, 0.62, 0.50, 0.30), Rect2(0.66, 0.56, 0.28, 0.36)]:
			var rb: Rect2 = b
			_rect(img, q.position.x + rb.position.x * q.size.x, q.position.y + rb.position.y * q.size.y, rb.size.x * q.size.x, rb.size.y * q.size.y, INK)
		for o in [0.0, 3.0]:
			var of := float(o)
			_rect(img, q.position.x - 4.0 - of, q.position.y - 4.0 - of, q.size.x + 8.0 + 2.0 * of, 1.5, RED)
			_rect(img, q.position.x - 4.0 - of, q.position.y + q.size.y + 2.5 + of, q.size.x + 8.0 + 2.0 * of, 1.5, RED)
			_rect(img, q.position.x - 4.0 - of, q.position.y - 4.0 - of, 1.5, q.size.y + 8.0 + 2.0 * of, RED)
			_rect(img, q.position.x + q.size.x + 2.5 + of, q.position.y - 4.0 - of, 1.5, q.size.y + 8.0 + 2.0 * of, RED)

		# hills to the west in hachure, and the Dunwich road winding up into them
		for i in range(26):
			var c := Vector2(fw * (0.05 + 0.18 * _hash(float(i), 1.0)), fh * (0.12 + 0.76 * _hash(float(i), 2.0)))
			for k in range(7):
				var a := PI * (0.15 + 0.7 * float(k) / 6.0)
				_line(img, c + Vector2(cos(a), -sin(a)) * 5.0, c + Vector2(cos(a), -sin(a)) * 11.0, 0.8, faint)
		var road := PackedVector2Array([Vector2(fw * 0.30, fh * 0.34), Vector2(fw * 0.22, fh * 0.30), Vector2(fw * 0.15, fh * 0.36), Vector2(fw * 0.09, fh * 0.27), Vector2(fw * 0.035, fh * 0.30)])
		for i in range(road.size() - 1):
			_dashes(img, road[i], road[i + 1], 1.4, INK, 6.0, 3.0)
		# the coast road north-east to Innsmouth, and the railway with its sleepers
		_dashes(img, Vector2(fw * 0.72, fh * 0.24), Vector2(fw * 0.965, fh * 0.07), 1.4, INK, 6.0, 3.0)
		var rail_a := Vector2(fw * 0.035, fh * 0.86)
		var rail_b := Vector2(fw * 0.965, fh * 0.70)
		_line(img, rail_a, rail_b, 1.2, INK)
		for i in range(46):
			var p := rail_a.lerp(rail_b, float(i) / 45.0)
			_line(img, p + Vector2(-1.0, -4.0), p + Vector2(1.0, 4.0), 1.0, INK)

		# north arrow and a line of lettering under it
		var na := Vector2(fw * 0.90, fh * 0.80)
		_line(img, na + Vector2(0.0, 20.0), na + Vector2(0.0, -20.0), 1.4, INK)
		_poly(img, PackedVector2Array([na + Vector2(-6.0, -10.0), na + Vector2(0.0, -26.0), na + Vector2(6.0, -10.0)]), RED)
		_lettering(img, fw * 0.60, fh * 0.885, fw * 0.24, 2, INK, 8.0)
		_neatline(img, 8.0, INK)
		return img
	)


# ----------------------------------------------------------------------------
# Plates and portraits
# ----------------------------------------------------------------------------

## A lithograph plate from the expedition's geology: a section through the strata above, and
## below it the specimen. Variant 0 is the five-pointed head; variant 1 the ribbed barrel body.
static func strata_plate(variant: int, aspect: float) -> ImageTexture:
	return _cached("strata_%d_%d" % [variant, int(round(aspect * 100.0))], func() -> Image:
		var h := 384
		var w := int(round(float(h) * aspect))
		var fw := float(w)
		var fh := float(h)
		var paper := Color(0.86, 0.82, 0.70)
		var img := _parchment(w, h, 500 + variant, paper, Color(0.66, 0.58, 0.44))
		var ink := Color(0.17, 0.15, 0.13)
		var faint := paper.lerp(ink, 0.35)
		_rect(img, 12.0, 12.0, fw - 24.0, 1.5, ink)
		_rect(img, 12.0, fh - 13.5, fw - 24.0, 1.5, ink)
		_rect(img, 12.0, 12.0, 1.5, fh - 24.0, ink)
		_rect(img, fw - 13.5, 12.0, 1.5, fh - 24.0, ink)

		# section: six beds dipping one way, each with its own conventional pattern, cut by a fault
		var x0 := 26.0
		var x1 := fw - 26.0
		var top := 30.0
		var bottom := fh * 0.46
		var beds := 6
		var fault := lerpf(x0, x1, 0.62 if variant == 0 else 0.40)
		var tones := [0.10, 0.30, 0.16, 0.40, 0.22, 0.34]
		for x in range(int(x0), int(x1)):
			var fx := float(x)
			var throw := 13.0 if fx > fault + (bottom - top) * 0.0 else 0.0
			for b in range(beds):
				var dip := (fx - x0) * (0.11 if variant == 0 else -0.09) + sin(fx * 0.045 + float(b)) * 3.0
				var y_a := top + float(b) * (bottom - top) / float(beds) + dip + throw
				var y_b := top + float(b + 1) * (bottom - top) / float(beds) + dip + throw
				var ya := clampf(y_a, top, bottom)
				var yb := clampf(y_b, top, bottom)
				if yb > ya:
					img.fill_rect(Rect2i(x, int(ya), 1, maxi(1, int(yb - ya))), paper.lerp(ink, float(tones[b])))
					img.fill_rect(Rect2i(x, int(ya), 1, 1), ink)
		# patterns over the beds: stipple, dashes, bricks
		for i in range(900):
			var px := lerpf(x0, x1, _hash(float(i), 11.0))
			var py := lerpf(top, bottom, _hash(float(i), 12.0))
			var kind := int(_hash(floorf(py / 22.0), 13.0) * 3.0)
			if kind == 0:
				_rect(img, px, py, 1.5, 1.5, ink)
			elif kind == 1:
				_rect(img, px, py, 6.0, 1.0, ink)
			else:
				_rect(img, px, py, 1.0, 5.0, faint)
		_line(img, Vector2(fault - 16.0, top), Vector2(fault + 16.0, bottom), 1.8, ink)
		_rect(img, x0, top, x1 - x0, 1.5, ink)
		_rect(img, x0, bottom, x1 - x0, 1.5, ink)
		_rect(img, x0, top, 1.5, bottom - top, ink)
		_rect(img, x1, top, 1.5, bottom - top + 1.5, ink)

		# the specimen
		var c := Vector2(fw * 0.5, fh * 0.70)
		if variant == 0:
			# five tapering arms about a centre, each ridged along its length
			for arm in range(5):
				var a := TAU * float(arm) / 5.0 - PI * 0.5
				var dir := Vector2(cos(a), sin(a))
				var side := Vector2(-dir.y, dir.x)
				var reach := fh * 0.155
				_poly(img, PackedVector2Array([c + side * 13.0, c + dir * reach, c - side * 13.0]), paper.lerp(ink, 0.30))
				_line(img, c + side * 13.0, c + dir * reach, 1.3, ink)
				_line(img, c - side * 13.0, c + dir * reach, 1.3, ink)
				_line(img, c, c + dir * reach * 0.9, 0.9, ink)
				for rib in range(1, 7):
					var at := c + dir * reach * float(rib) / 7.5
					var half := 12.0 * (1.0 - float(rib) / 7.5)
					_line(img, at - side * half, at + side * half, 0.8, faint)
			_disc(img, c, 11.0, paper.lerp(ink, 0.55), 14)
			_ring(img, c, 11.0, 1.2, ink, 20)
		else:
			# a barrel-shaped trunk, ribbed lengthwise, with the stubs of five limbs at its middle
			var hw := fw * 0.17
			var hh := fh * 0.165
			var outline := PackedVector2Array()
			for i in range(32):
				var a := TAU * float(i) / 32.0
				var bulge := 1.0 + 0.10 * cos(a * 2.0)
				outline.append(c + Vector2(cos(a) * hw * bulge, sin(a) * hh))
			_poly(img, outline, paper.lerp(ink, 0.28))
			for i in range(outline.size()):
				_line(img, outline[i], outline[(i + 1) % outline.size()], 1.3, ink)
			for rib in range(-3, 4):
				var rx := float(rib) / 4.0
				var bow := sqrt(maxf(0.0, 1.0 - rx * rx))
				var prev := c + Vector2(rx * hw, -hh * bow)
				for s in range(1, 13):
					var t := float(s) / 12.0
					var y := lerpf(-hh * bow, hh * bow, t)
					var nxt := c + Vector2(rx * hw * (1.0 + 0.10 * cos(t * PI * 2.0 + PI)), y)
					_line(img, prev, nxt, 0.9, ink if rib % 2 == 0 else faint)
					prev = nxt
			for limb in [-1.0, 1.0]:
				var lf := float(limb)
				_line(img, c + Vector2(lf * hw * 1.05, 0.0), c + Vector2(lf * hw * 1.55, -8.0), 2.2, ink)
				_line(img, c + Vector2(lf * hw * 1.05, 6.0), c + Vector2(lf * hw * 1.50, 12.0), 1.6, ink)
		# figure number and caption
		_lettering(img, fw * 0.24, fh - 40.0, fw * 0.52, 2, ink, 20.0 + float(variant), false)
		_rect(img, fw * 0.5 - 12.0, bottom + 12.0, 24.0, 2.0, ink)
		return img
	)


## How brightly a point on a rounded form is lit by a lamp high on the left. nx, ny run -1..1 across it.
static func _form_light(nx: float, ny: float) -> float:
	var nz := sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny))
	return nx * -0.56 + ny * -0.44 + nz * 0.70


## Oil portrait of a past member of the faculty, lit from high on the left as Rembrandt lit his
## sitters: one side of the face in light, the other in shadow but for a patch on the cheek.
## Four sitters: 0 grey and moustached, 1 dark-haired and spectacled, 2 white-bearded, 3 young.
static func portrait(variant: int) -> ImageTexture:
	return _cached("portrait_%d" % variant, func() -> Image:
		var w := 192
		var h := 264
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var grounds: Array[Color] = [Color(0.150, 0.105, 0.065), Color(0.085, 0.110, 0.100), Color(0.140, 0.080, 0.065), Color(0.095, 0.085, 0.115)]
		var robes: Array[Color] = [Color(0.085, 0.080, 0.095), Color(0.170, 0.110, 0.075), Color(0.080, 0.100, 0.150), Color(0.125, 0.085, 0.075)]
		var hoods: Array[Color] = [Color(0.45, 0.10, 0.09), Color(0.55, 0.42, 0.14), Color(0.10, 0.24, 0.36), Color(0.36, 0.34, 0.30)]
		var hairs: Array[Color] = [Color(0.56, 0.54, 0.50), Color(0.13, 0.09, 0.06), Color(0.80, 0.78, 0.72), Color(0.24, 0.15, 0.08)]
		var v4 := variant % 4
		var ground: Color = grounds[v4]
		var robe: Color = robes[v4]
		var hood: Color = hoods[v4]
		var hair: Color = hairs[v4]
		var skin_light := Color(0.86, 0.68, 0.52)
		var skin_mid := Color(0.62, 0.42, 0.29)
		var skin_dark := Color(0.20, 0.12, 0.08)
		var turn := (float(v4 % 3) - 1.0) * 0.035 # which way the sitter leans
		var cx := 0.50 + turn
		var head_y := 0.35
		var head_rx := 0.195
		var head_ry := 0.235
		var bald := v4 == 2
		for y in range(h):
			var v := float(y) / float(h)
			for x in range(w):
				var u := float(x) / float(w)
				# ground: dark, with a warm glow behind the lit side of the head
				var glow := clampf(1.0 - Vector2((u - cx + 0.16) * 1.3, (v - 0.34) * 1.0).length() * 1.7, 0.0, 1.0)
				var c := ground.lerp(ground.lightened(0.30), glow * glow)

				# robe over sloping shoulders, lit along the near shoulder
				var sx := (u - cx) / 0.50
				var shoulder := 0.615 + sx * sx * 0.20 # the shoulder line falls away from the neck
				if v > shoulder:
					var fold := 0.5 + 0.5 * sin((u - cx) * 46.0 + v * 9.0)
					c = robe.lerp(robe.lightened(0.34), clampf((cx - u) * 2.2 + 0.15, 0.0, 1.0) * (0.55 + 0.45 * fold))
					# academic hood: a band of colour falling in a V from each shoulder
					var band := absf(absf(u - cx) - (0.075 + (v - 0.60) * 0.42))
					if band < 0.024 and v > 0.62:
						c = hood.lerp(hood.darkened(0.45), clampf((u - cx) * 3.0 + 0.5, 0.0, 1.0))
					# shirt front, wing collar and necktie in the V
					var open := 0.03 + (v - 0.600) * 0.30
					if absf(u - cx) < open and v < 0.90:
						c = Color(0.80, 0.76, 0.67).darkened(clampf((u - cx) * 4.0 + 0.15, 0.0, 0.5))
						if absf(u - cx) < 0.022 + (v - 0.62) * 0.03:
							c = hood.darkened(0.30)
				# neck, in the shadow of the jaw
				if absf(u - cx) < 0.095 and v > head_y + 0.12 and v < 0.66:
					c = skin_mid.lerp(skin_dark, clampf((u - cx) * 7.0 + 0.55, 0.0, 1.0))

				# head
				var nx := (u - cx) / head_rx
				var ny := (v - head_y) / head_ry
				# the jaw narrows below the cheekbones
				var jaw := 1.0 - 0.24 * clampf(ny, 0.0, 1.0)
				var inside := (nx / jaw) * (nx / jaw) + ny * ny
				if inside < 1.0:
					var lit := smoothstep(-0.10, 0.78, _form_light(nx / jaw, ny))
					c = skin_dark.lerp(skin_mid, smoothstep(0.0, 0.45, lit)).lerp(skin_light, smoothstep(0.42, 1.0, lit))
					# the patch of light on the shadowed cheek
					var patch := Vector2((nx - 0.36) / 0.20, (ny - 0.16) / 0.20).length()
					if patch < 1.0:
						c = c.lerp(skin_mid.lightened(0.12), (1.0 - patch) * 0.75)
					# eye sockets under the brow, with a glint in each eye
					for ex in [-0.34, 0.36]:
						var e := Vector2((nx - float(ex)) / 0.23, (ny + 0.10) / 0.11).length()
						if e < 1.0:
							c = c.lerp(skin_dark, (1.0 - e) * 0.80)
						if Vector2((nx - float(ex) + 0.03) / 0.045, (ny + 0.10) / 0.045).length() < 1.0:
							c = Color(0.08, 0.06, 0.05)
						if Vector2((nx - float(ex) + 0.06) / 0.020, (ny + 0.125) / 0.020).length() < 1.0:
							c = Color(0.86, 0.82, 0.74)
					# nose: a lit ridge and the shadow it throws
					if absf(nx + 0.02) < 0.035 and ny > -0.14 and ny < 0.26:
						c = c.lerp(skin_light, 0.50)
					if nx > 0.02 and nx < 0.15 and ny > 0.02 and ny < 0.30:
						c = c.lerp(skin_dark, 0.50 * (1.0 - (nx - 0.02) / 0.13))
					# mouth, and the light on the lower lip
					if absf(ny - 0.46) < 0.022 and absf(nx) < 0.26:
						c = Color(0.25, 0.10, 0.08)
					if absf(ny - 0.52) < 0.020 and absf(nx + 0.03) < 0.15:
						c = c.lerp(Color(0.72, 0.42, 0.34), 0.5)
					# whiskers
					if v4 == 0 and ny > 0.33 and ny < 0.45 and absf(nx) < 0.30:
						c = hair.darkened(0.15 + 0.3 * clampf(nx + 0.3, 0.0, 1.0))
					if v4 == 2 and ny > 0.36 + absf(nx) * 0.12 and absf(ny - 0.46) > 0.022:
						c = hair.darkened(0.28 + 0.40 * clampf(nx * 0.8 + 0.35, 0.0, 1.0) + 0.12 * _hash(float(x / 2), float(y / 3)))
					# hair: receding, parted, or only at the sides
					var line := -0.50 + absf(nx + 0.15) * 0.22 if not bald else -2.0
					if v4 == 0:
						line = -0.62 + absf(nx) * 0.10
					if ny < line or (absf(nx) > 0.80 and ny < 0.05):
						var sheen := 0.5 + 0.5 * sin(nx * 26.0 + ny * 7.0)
						c = hair.darkened(clampf(0.20 + nx * 0.45, 0.0, 0.7)).lerp(hair, sheen * 0.35)
				# spectacles on the second sitter
				if v4 == 1:
					for ex2 in [-0.34, 0.36]:
						var ring := Vector2(((u - cx) / head_rx - float(ex2)) / 0.26, ((v - head_y) / head_ry + 0.10) / 0.19).length()
						if absf(ring - 1.0) < 0.10:
							c = Color(0.62, 0.50, 0.24)
				# brushwork: short strokes that follow the form, then old varnish and a dark surround
				var stroke := (_hash(float(x / 3), float((y + x / 4) / 2)) - 0.5) * 0.060
				c = Color(c.r + stroke + 0.018, c.g + stroke + 0.010, c.b + stroke - 0.012)
				var vig := clampf(Vector2((u - 0.5) * 1.15, v - 0.47).length() * 1.30, 0.0, 1.0)
				img.set_pixel(x, y, c.darkened(pow(vig, 2.2) * 0.62))
		# craquelure: fine cracks in the varnish
		for i in range(70):
			var p := Vector2(_hash(float(i), 31.0) * float(w), _hash(float(i), 32.0) * float(h))
			var a := _hash(float(i), 33.0) * TAU
			for s in range(int(6.0 + _hash(float(i), 34.0) * 14.0)):
				a += (_hash(float(i), float(s)) - 0.5) * 0.9
				p += Vector2(cos(a), sin(a))
				if p.x >= 0.0 and p.x < float(w) and p.y >= 0.0 and p.y < float(h):
					img.set_pixel(int(p.x), int(p.y), img.get_pixel(int(p.x), int(p.y)).darkened(0.16))
		return img
	)


# ----------------------------------------------------------------------------
# Papers for the noticeboard and the desk
# ----------------------------------------------------------------------------

## Front page of the Arkham Advertiser: masthead between rules, a headline, four columns of type
## and a half-tone picture.
static func newspaper(aspect: float) -> ImageTexture:
	return _cached("advertiser_%d" % int(round(aspect * 100.0)), func() -> Image:
		var h := 384
		var w := int(round(float(h) * aspect))
		var fw := float(w)
		var fh := float(h)
		var paper := Color(0.80, 0.76, 0.63)
		var img := _parchment(w, h, 12, paper, Color(0.62, 0.55, 0.40))
		var ink := Color(0.13, 0.11, 0.09)
		var m := 14.0
		# masthead: heavy blackletter blocks between a thick and a thin rule
		_rect(img, m, m, fw - 2.0 * m, 2.0, ink)
		var mx := m + 12.0
		var k := 0
		while mx < fw - m - 20.0:
			var bw := 8.0 + _hash(float(k), 40.0) * 9.0
			_rect(img, mx, m + 9.0, bw, 20.0, ink)
			_rect(img, mx + bw * 0.35, m + 13.0, 2.0, 12.0, paper) # the counter of each letter
			mx += bw + (9.0 if k == 5 else 3.0)
			k += 1
		_rect(img, m, m + 35.0, fw - 2.0 * m, 3.0, ink)
		_lettering(img, m, m + 42.0, fw - 2.0 * m, 1, ink, 41.0, false)
		_rect(img, m, m + 49.0, fw - 2.0 * m, 1.0, ink)
		# headline across all columns, and a deck under it
		_lettering(img, m, m + 58.0, fw - 2.0 * m, 1, ink, 42.0)
		_rect(img, m + 6.0, m + 70.0, fw - 2.0 * m - 12.0, 5.0, ink.lightened(0.15))
		_rect(img, m + 6.0, m + 70.0, (fw - 2.0 * m) * 0.18, 5.0, paper)
		# four columns with rules between
		var cols := 4
		var gutter := 7.0
		var col_w := (fw - 2.0 * m - gutter * float(cols - 1)) / float(cols)
		var top := m + 86.0
		for ci in range(cols):
			var cx := m + float(ci) * (col_w + gutter)
			if ci > 0:
				_rect(img, cx - gutter * 0.5, top, 1.0, fh - m - top, ink.lightened(0.25))
			var y := top
			var pic := ci == 1 or ci == 2
			if pic:
				# the half-tone picture spans the two middle columns: dots sized by a dark shape
				if ci == 1:
					var pw := col_w * 2.0 + gutter
					var ph := fh * 0.22
					_rect(img, cx, y, pw, ph, paper.darkened(0.12))
					for dy in range(0, int(ph), 3):
						for dx in range(0, int(pw), 3):
							var pu := float(dx) / pw
							var pv := float(dy) / ph
							var peak := clampf(1.2 - absf(pu - 0.5) * 2.6 - (1.0 - pv) * 0.9, 0.0, 1.0) # a mountain
							if _hash(float(dx), float(dy)) < 0.25 + peak * 0.7:
								_rect(img, cx + float(dx), y + float(dy), 2.0, 2.0, ink)
					_rect(img, cx, y, pw, 1.0, ink)
					_rect(img, cx, y + ph, pw, 1.0, ink)
				y += fh * 0.22 + 8.0
			var para := 0
			while y < fh - m - 3.0:
				var last := _hash(float(ci), y) < 0.13
				var x := cx + (5.0 if para == 0 else 0.0)
				var end := cx + col_w * (0.55 if last else 1.0)
				var wi := 0
				while x < end:
					var word := 3.0 + _hash(float(wi) + y, float(ci)) * 8.0
					_rect(img, x, y, minf(word, end - x), 1.6, ink.lightened(0.18))
					x += word + 2.0
					wi += 1
				para = 0 if last else para + 1
				y += 4.0 if not last else 7.0
		return img
	)


## A Western Union telegram: ruled border, printed heading, pasted strips of tape and a date stamp.
static func telegram(aspect: float) -> ImageTexture:
	return _cached("telegram_%d" % int(round(aspect * 100.0)), func() -> Image:
		var h := 320
		var w := int(round(float(h) * aspect))
		var fw := float(w)
		var fh := float(h)
		var paper := Color(0.86, 0.80, 0.55)
		var img := _parchment(w, h, 55, paper, Color(0.66, 0.56, 0.32))
		var ink := Color(0.14, 0.13, 0.20)
		for o in [8.0, 12.0]:
			var of := float(o)
			var t := 2.0 if of < 10.0 else 1.0
			_rect(img, of, of, fw - 2.0 * of, t, ink)
			_rect(img, of, fh - of - t, fw - 2.0 * of, t, ink)
			_rect(img, of, of, t, fh - 2.0 * of, ink)
			_rect(img, fw - of - t, of, t, fh - 2.0 * of, ink)
		# heading: the company's name in heavy capitals, with the small print of the form
		var hx := 24.0
		var k := 0
		while hx < fw - 34.0:
			var bw := 9.0 + _hash(float(k), 50.0) * 7.0
			_rect(img, hx, 22.0, bw, 15.0, ink)
			hx += bw + (12.0 if k == 6 else 3.0)
			k += 1
		_lettering(img, 22.0, 44.0, fw - 44.0, 3, ink.lightened(0.2), 51.0, false)
		_rect(img, 20.0, 66.0, fw - 40.0, 1.5, ink)
		# the message: strips of white tape, typed in capitals and pasted on a little crooked
		var y := 80.0
		var strip := 0
		while y < fh - 60.0:
			var skew := (_hash(float(strip), 52.0) - 0.5) * 5.0
			var sw := (fw - 52.0) * (0.62 + 0.38 * _hash(float(strip), 53.0))
			_poly(img, PackedVector2Array([Vector2(24.0, y + skew), Vector2(24.0 + sw, y - skew), Vector2(24.0 + sw, y - skew + 15.0), Vector2(24.0, y + skew + 15.0)]), Color(0.92, 0.90, 0.82))
			var x := 30.0
			var wi := 0
			while x < 18.0 + sw:
				var word := 9.0 + _hash(float(wi), float(strip) + 54.0) * 22.0
				var ty := y + 5.0 + lerpf(skew, -skew, (x - 24.0) / sw)
				_rect(img, x, ty, minf(word, 18.0 + sw - x), 4.5, Color(0.12, 0.11, 0.13))
				x += word + 7.0
				wi += 1
			y += 24.0
			strip += 1
		# round date stamp, struck a little off square
		var sc := Vector2(fw - 54.0, fh - 44.0)
		_ring(img, sc, 22.0, 2.0, Color(0.48, 0.14, 0.34), 28)
		_ring(img, sc, 15.0, 1.0, Color(0.48, 0.14, 0.34), 22)
		_rect(img, sc.x - 11.0, sc.y - 2.0, 22.0, 4.0, Color(0.48, 0.14, 0.34))
		return img
	)


## A sepia photograph from the ice: a tent and sledge under a jagged range, in a white border.
static func expedition_photo(aspect: float) -> ImageTexture:
	return _cached("photo_%d" % int(round(aspect * 100.0)), func() -> Image:
		var h := 288
		var w := int(round(float(h) * aspect))
		var fw := float(w)
		var fh := float(h)
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.84, 0.80, 0.70))
		var b := 12.0
		var dark := Color(0.13, 0.09, 0.06)
		var mid := Color(0.46, 0.36, 0.25)
		var pale := Color(0.80, 0.72, 0.58)
		var horizon := fh * 0.58
		for y in range(int(b), int(fh - b * 1.6)):
			var t := (float(y) - b) / (fh - b * 2.6)
			# sky darkening upward, snow brightening toward the camera
			var c := mid.lerp(pale, t * 1.5) if float(y) < horizon else pale.lerp(Color(0.90, 0.84, 0.72), (float(y) - horizon) / (fh - horizon))
			img.fill_rect(Rect2i(int(b), y, int(fw - 2.0 * b), 1), c)
		# the range
		var ridge := PackedVector2Array([Vector2(b, horizon)])
		var x := b
		var i := 0
		while x < fw - b:
			ridge.append(Vector2(x, horizon - fh * (0.10 + 0.26 * _hash(float(i), 60.0))))
			x += 9.0 + _hash(float(i), 61.0) * 14.0
			i += 1
		ridge.append(Vector2(fw - b, horizon))
		_poly(img, ridge, dark.lerp(mid, 0.25))
		# tent, sledge, and two figures for scale
		var tx := fw * 0.38
		var gy := fh * 0.76
		_poly(img, PackedVector2Array([Vector2(tx - 30.0, gy), Vector2(tx, gy - 40.0), Vector2(tx + 30.0, gy)]), mid.darkened(0.25))
		_poly(img, PackedVector2Array([Vector2(tx, gy - 40.0), Vector2(tx + 30.0, gy), Vector2(tx + 8.0, gy)]), dark)
		_line(img, Vector2(tx, gy - 40.0), Vector2(tx, gy - 50.0), 1.5, dark)
		_rect(img, fw * 0.60, gy - 7.0, 44.0, 6.0, dark)
		_line(img, Vector2(fw * 0.60 - 6.0, gy), Vector2(fw * 0.60 + 52.0, gy), 1.5, dark)
		for fx in [0.72, 0.78]:
			var px := fw * float(fx)
			_rect(img, px - 2.5, gy - 21.0, 5.0, 21.0, dark)
			_disc(img, Vector2(px, gy - 25.0), 4.0, dark, 10)
		# grain, a faded corner, and the border's fine line
		for y in range(int(b), int(fh - b * 1.6)):
			for gx in range(int(b), int(fw - b)):
				var g := (_hash(float(gx), float(y)) - 0.5) * 0.07
				var fade := clampf(1.0 - Vector2(float(gx) - b, float(y) - b).length() / (fw * 0.55), 0.0, 1.0) * 0.20
				var p := img.get_pixel(gx, y)
				img.set_pixel(gx, y, Color(p.r + g + fade, p.g + g + fade * 0.9, p.b + g + fade * 0.7, 1.0))
		_lettering(img, b + 4.0, fh - b * 1.25, fw * 0.5, 1, dark.lightened(0.3), 62.0, false)
		return img
	)


## A blob of red sealing wax pressed with a five-pointed seal. Transparent round the edge.
static func wax_seal() -> ImageTexture:
	return _cached("wax_seal", func() -> Image:
		var s := 64
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.5, 0.08, 0.06, 0.0))
		var c := Vector2(32.0, 32.0)
		var blob := PackedVector2Array()
		for i in range(28):
			var a := TAU * float(i) / 28.0
			blob.append(c + Vector2(cos(a), sin(a)) * (26.0 + 3.5 * sin(a * 5.0 + 1.0) + 2.0 * sin(a * 9.0)))
		_poly(img, blob, Color(0.50, 0.07, 0.06, 1.0))
		_disc(img, c, 19.0, Color(0.40, 0.05, 0.05, 1.0), 20)
		_ring(img, c + Vector2(-1.0, -1.0), 19.0, 1.4, Color(0.72, 0.20, 0.16, 1.0), 22, 150.0, 300.0)
		var star := PackedVector2Array()
		for i in range(10):
			var a := TAU * float(i) / 10.0 - PI * 0.5
			star.append(c + Vector2(cos(a), sin(a)) * (13.0 if i % 2 == 0 else 5.2))
		_poly(img, star, Color(0.62, 0.12, 0.10, 1.0))
		return img
	)
