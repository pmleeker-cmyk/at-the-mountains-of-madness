class_name ExpeditionHorizons
extends Node3D
## The far distance of the expedition chapters, behind everything that is built in 3D.
##
##   Chapter I (out on the ice) and Chapter III (the rim): two ranges of black sawtooth
##   mountains with terraced Elder ruins on their shoulders, an aurora above them, and
##   curtains of snow blown off the ice between them.
##   Chapter II (the sea): the vault's far arches, glowing spires beyond them, and light
##   from the water moving on the stone behind the walking lane.
##
## Each layer is one wide quad that follows the camera. Its picture repeats sideways and is
## slid by the camera's position, so a layer with parallax 0.9 appears to stand ten times
## further off than the lane. Nothing here is built in Chapter 0 or Chapter IV.

const TILE_PX := Vector2i(512, 256)

## body, lit face, rim line and ruin window colours; aurora tint; snow tint.
const PALETTES := {
	1: {"body": Color(0.020, 0.030, 0.052), "face": Color(0.085, 0.120, 0.170), "rim": Color(0.36, 0.56, 0.72), "slit": Color(0.30, 0.82, 0.92), "aurora": Color(0.30, 0.95, 0.70), "snow": Color(0.82, 0.90, 1.0)},
	3: {"body": Color(0.018, 0.012, 0.036), "face": Color(0.085, 0.060, 0.150), "rim": Color(0.62, 0.40, 0.98), "slit": Color(0.80, 0.52, 1.0), "aurora": Color(0.66, 0.40, 1.0), "snow": Color(0.84, 0.78, 1.0)},
}
const SEA := {"body": Color(0.010, 0.030, 0.036), "rim": Color(0.16, 0.62, 0.62), "glow": Color(0.10, 0.52, 0.52), "spire": Color(0.020, 0.075, 0.080), "light": Color(0.42, 1.0, 0.90)}

static var _cache: Dictionary = {}

## {"node": MeshInstance3D, "mat": StandardMaterial3D, "name": String, "parallax": float, "tile_m": float, "drift": float, "alpha": float, "shimmer": float}
var layers: Array[Dictionary] = []
var caustics: MeshInstance3D
var chapter: int = 0
var _time: float = 0.0


static func _cached(key: String, builder: Callable) -> ImageTexture:
	if not _cache.has(key):
		var img: Image = builder.call()
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## Which chapters have a far horizon.
static func has_horizon(for_chapter: int) -> bool:
	return for_chapter in [1, 2, 3]


# ----------------------------------------------------------------------------
# Drawing helpers
# ----------------------------------------------------------------------------

## Noise that comes back to where it started after `period` steps, so a picture tiles.
static func _loop(noise: FastNoiseLite, x: float, period: float, radius: float, lane: float = 0.0) -> float:
	var a := TAU * x / period
	return noise.get_noise_3d(cos(a) * radius, sin(a) * radius, lane)


static func _rect(img: Image, x: float, y: float, w: float, h: float, col: Color) -> void:
	var r := Rect2i(int(round(x)), int(round(y)), maxi(1, int(round(w))), maxi(1, int(round(h)))).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, col)


## Filled polygon, one horizontal span at a time.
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


static func _glow(img: Image, c: Vector2, radius: float, col: Color, strength: float) -> void:
	for y in range(maxi(0, int(c.y - radius)), mini(img.get_height() - 1, int(c.y + radius)) + 1):
		for x in range(maxi(0, int(c.x - radius)), mini(img.get_width() - 1, int(c.x + radius)) + 1):
			var d := Vector2(float(x), float(y)).distance_to(c) / radius
			if d < 1.0:
				var k := (1.0 - d) * (1.0 - d) * strength
				var p := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(p.r + col.r * k, p.g + col.g * k, p.b + col.b * k, maxf(p.a, k)))


## A terraced Elder tower with a five-pointed crown, standing on the ridge at (x, y).
static func _elder_ruin(img: Image, x: float, y: float, size: float, body: Color, slit: Color) -> void:
	var w := size
	var top := y
	for tier in range(4):
		var th := size * (0.62 - 0.08 * float(tier))
		_rect(img, x - w * 0.5, top - th, w, th + 2.0, body)
		top -= th
		w *= 0.74
	# three of the five points show from any one side
	for k in range(-1, 2):
		var px := x + float(k) * w * 0.62
		var ph := size * (0.55 if k == 0 else 0.36)
		_poly(img, PackedVector2Array([Vector2(px - size * 0.12, top), Vector2(px, top - ph), Vector2(px + size * 0.12, top)]), body)
	_rect(img, x - 0.5, y - size * 1.25, 1.0, size * 0.55, slit)


# ----------------------------------------------------------------------------
# Pictures
# ----------------------------------------------------------------------------

## Height of a range's skyline at every column, as a share of the picture (0 = bottom, 1 = top).
## Sawtoothed: ridged noise in three sizes, so there are peaks, shoulders and teeth.
static func skyline(seed_value: int, base: float, relief: float) -> PackedFloat32Array:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 1.0
	var out := PackedFloat32Array()
	var w := float(TILE_PX.x)
	for x in range(TILE_PX.x):
		var big := pow(1.0 - absf(_loop(noise, float(x), w, 0.75)), 2.2)
		var mid := 1.0 - absf(_loop(noise, float(x), w, 2.6, 7.0))
		var teeth := 1.0 - absf(_loop(noise, float(x), w, 9.0, 13.0))
		out.append(clampf(base + relief * (big * 0.62 + mid * 0.26 + teeth * 0.12), 0.04, 0.97))
	return out


## One range of mountains, transparent above its skyline. `ruins` puts Elder towers on its shoulders.
static func range_texture(pal_key: int, seed_value: int, base: float, relief: float, ruins: int) -> ImageTexture:
	return _cached("range_%d_%d_%d" % [pal_key, seed_value, ruins], func() -> Image:
		var pal: Dictionary = PALETTES[pal_key]
		var body: Color = pal["body"]
		var face: Color = pal["face"]
		var rim: Color = pal["rim"]
		var w := TILE_PX.x
		var h := TILE_PX.y
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(body.r, body.g, body.b, 0.0))
		var line := skyline(seed_value, base, relief)
		for x in range(w):
			var top := int((1.0 - line[x]) * float(h))
			img.fill_rect(Rect2i(x, top, 1, h - top), body)
			# slopes that fall away to the right catch the low light; the others stay black
			var fall := line[x] - line[(x + 3) % w]
			if fall > 0.004:
				var lit_h := int(clampf(fall * 900.0, 3.0, 46.0))
				img.fill_rect(Rect2i(x, top, 1, mini(lit_h, h - top)), body.lerp(face, clampf(fall * 60.0, 0.25, 1.0)))
			img.fill_rect(Rect2i(x, top, 1, 2), rim.darkened(0.35))
		# haze thickens toward the foot of the range
		var foot := Image.create(1, h / 3, false, Image.FORMAT_RGBA8)
		for y in range(h / 3):
			foot.set_pixel(0, y, Color(face.r, face.g, face.b, 0.55 * float(y) / float(h / 3)))
		foot.resize(w, h / 3, Image.INTERPOLATE_NEAREST)
		var hazed := img.duplicate() as Image
		hazed.blend_rect(foot, Rect2i(0, 0, w, h / 3), Vector2i(0, h - h / 3))
		for y in range(h - h / 3, h): # keep the haze only where there is mountain
			for x in range(w):
				if img.get_pixel(x, y).a > 0.5:
					img.set_pixel(x, y, hazed.get_pixel(x, y))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 31 + 7
		for i in range(ruins):
			var rx := int((float(i) + rng.randf_range(0.25, 0.75)) / float(ruins) * float(w)) % w
			var ry := (1.0 - line[rx]) * float(h) + 3.0
			_elder_ruin(img, float(rx), ry, rng.randf_range(9.0, 15.0), body.darkened(0.25), pal["slit"])
		return img
	)


## Aurora: hanging curtains, brightest along their lower hem. White; the material tints it.
static func aurora_texture() -> ImageTexture:
	return _cached("aurora", func() -> Image:
		var w := 256
		var h := 128
		var noise := FastNoiseLite.new()
		noise.seed = 9
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		noise.frequency = 1.0
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for x in range(w):
			var fx := float(x)
			var strength := clampf(_loop(noise, fx, float(w), 1.1) * 0.9 + 0.45, 0.0, 1.0)
			var hem := 0.62 + 0.20 * _loop(noise, fx, float(w), 0.7, 5.0) # how low this fold hangs
			var ray := 0.72 + 0.28 * _loop(noise, fx, float(w), 22.0, 9.0)
			for y in range(h):
				var v := float(y) / float(h - 1)
				var a := 0.0
				if v <= hem:
					a = pow(clampf(v / hem, 0.0, 1.0), 2.4) # fades upward into the dark
				else:
					a = clampf(1.0 - (v - hem) / 0.07, 0.0, 1.0) # a short soft edge below the hem
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a * strength * ray, 0.0, 1.0)))
		return img
	)


## Snow torn off the ice in slanting sheets. White; the material tints it.
static func snow_curtain_texture() -> ImageTexture:
	return _cached("snow_curtain", func() -> Image:
		var w := 256
		var h := 128
		var noise := FastNoiseLite.new()
		noise.seed = 44
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 1.0
		noise.fractal_octaves = 3
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var v := float(y) / float(h - 1)
			var edge := smoothstep(0.0, 0.25, v) * smoothstep(1.0, 0.70, v)
			for x in range(w):
				# the sheets lean with the wind: sample along a slant
				var n := _loop(noise, float(x) + float(y) * 0.9, float(w), 2.2, float(y) * 0.012) * 0.5 + 0.5
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf((n - 0.42) * 2.2, 0.0, 1.0) * edge))
		return img
	)


## The far wall of the sea-cavern: a row of vaulted arches hung with stone teeth.
## The openings are transparent, so the glow and spires beyond show through.
static func cavern_arches_texture() -> ImageTexture:
	return _cached("cavern_arches", func() -> Image:
		var w := TILE_PX.x
		var h := TILE_PX.y
		var body: Color = SEA["body"]
		var rim: Color = SEA["rim"]
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(body)
		var shore := int(float(h) * 0.80)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2
		# three arches of different spans, with thick piers between them
		var spans := [[18.0, 168.0, 0.60], [206.0, 318.0, 0.44], [352.0, 494.0, 0.54]]
		for sp in spans:
			var a: float = sp[0]
			var b: float = sp[1]
			var rise: float = float(sp[2]) * float(h)
			var c := (a + b) * 0.5
			var hw := (b - a) * 0.5
			var spring := float(shore) - rise * 0.30
			for x in range(int(a), int(b)):
				var t := (float(x) - c) / hw
				# a pointed vault: steeper than a round arch at the crown
				var crown := spring - rise * 0.70 * pow(maxf(0.0, 1.0 - absf(t)), 0.62)
				var tooth := 0.0
				if rng.randf() < 0.07:
					tooth = rng.randf_range(6.0, 34.0)
				var top := int(crown + tooth)
				if top < shore:
					img.fill_rect(Rect2i(x, top, 1, shore - top), Color(body.r, body.g, body.b, 0.0))
					img.fill_rect(Rect2i(x, maxi(0, top - 2), 1, 2), rim.darkened(0.45))
			_rect(img, a - 2.0, spring - rise * 0.2, 2.0, float(shore) - spring + rise * 0.2, rim.darkened(0.5))
			_rect(img, b, spring - rise * 0.2, 2.0, float(shore) - spring + rise * 0.2, rim.darkened(0.5))
		# masonry courses on the piers, and the far shore under the arches
		for y in range(24, shore, 22):
			for x in range(0, w, 4):
				if img.get_pixel(x, y).a > 0.5:
					img.fill_rect(Rect2i(x, y, 4, 1), body.lightened(0.035))
		img.fill_rect(Rect2i(0, shore, w, 3), rim.darkened(0.6))
		return img
	)


## Beyond the arches: glowing water-light low down and a far coast of luminous spires.
static func sea_deep_texture() -> ImageTexture:
	return _cached("sea_deep", func() -> Image:
		var w := TILE_PX.x
		var h := TILE_PX.y
		var glow: Color = SEA["glow"]
		var spire: Color = SEA["spire"]
		var light: Color = SEA["light"]
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(glow.r, glow.g, glow.b, 0.0))
		var water := int(float(h) * 0.78)
		for y in range(h):
			var v := float(y) / float(h)
			# brightest just above the water, dying away upward into the vault
			var a := clampf(1.0 - absf(v - 0.74) / 0.34, 0.0, 1.0)
			img.fill_rect(Rect2i(0, y, w, 1), Color(glow.r, glow.g, glow.b, a * a * 0.62))
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		var lights: Array[Vector2] = []
		var x := 6.0
		while x < float(w) - 6.0:
			var sh := rng.randf_range(0.10, 0.34) * float(h)
			var sw := rng.randf_range(5.0, 11.0)
			_poly(img, PackedVector2Array([Vector2(x - sw, float(water)), Vector2(x - sw * 0.35, float(water) - sh * 0.72), Vector2(x, float(water) - sh), Vector2(x + sw * 0.35, float(water) - sh * 0.72), Vector2(x + sw, float(water))]), Color(spire.r, spire.g, spire.b, 1.0))
			for k in range(rng.randi_range(1, 3)):
				lights.append(Vector2(x + rng.randf_range(-2.0, 2.0), float(water) - sh * rng.randf_range(0.25, 0.92)))
			x += rng.randf_range(14.0, 34.0)
		img.fill_rect(Rect2i(0, water, w, h - water), Color(spire.r, spire.g, spire.b, 1.0))
		for p in lights:
			_glow(img, p, 6.0, light, 0.85)
			# and its reflection, drawn out on the black water
			_glow(img, Vector2(p.x, float(water) + (float(water) - p.y) * 0.35 + 4.0), 4.0, light, 0.28)
		return img
	)


## The bright net that light makes on stone after passing through moving water. Tiles both ways.
static func caustics_texture() -> ImageTexture:
	return _cached("caustics", func() -> Image:
		var s := 128
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in range(s):
			var v := float(y) / float(s)
			for x in range(s):
				var u := float(x) / float(s)
				var c := sin(TAU * (3.0 * u + 0.30 * sin(TAU * 2.0 * v))) + sin(TAU * (2.0 * v + 0.30 * sin(TAU * 3.0 * u))) + sin(TAU * (2.0 * u + 3.0 * v))
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, pow(1.0 - absf(c) / 3.0, 7.0)))
		return img
	)


# ----------------------------------------------------------------------------
# Building and moving the layers
# ----------------------------------------------------------------------------

func _layer(layer_name: String, tex: Texture2D, tint: Color, additive: bool, size: Vector2, centre_y: float, z: float, tile_m: float, parallax: float, drift: float = 0.0, shimmer: float = 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.texture_repeat = true
	mat.uv1_scale = Vector3(size.x / tile_m, 1.0, 1.0)
	mat.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = layer_name
	mi.mesh = quad
	mi.position = Vector3(0.0, centre_y, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	layers.append({"node": mi, "mat": mat, "name": layer_name, "parallax": parallax, "tile_m": tile_m, "drift": drift, "alpha": tint.a, "shimmer": shimmer})


func build(for_chapter: int) -> void:
	name = "ExpeditionHorizons"
	chapter = for_chapter
	if for_chapter == 1 or for_chapter == 3:
		var pal: Dictionary = PALETTES[for_chapter]
		var aurora: Color = pal["aurora"]
		var snow: Color = pal["snow"]
		_layer("Aurora", aurora_texture(), Color(aurora.r, aurora.g, aurora.b, 0.36), true, Vector2(130.0, 15.0), 15.5, -48.0, 65.0, 0.96, 0.35, 0.30)
		_layer("FarRange", range_texture(for_chapter, 30000, 0.30, 0.66, 2), Color.WHITE, false, Vector2(130.0, 27.0), 9.5, -45.0, 65.0, 0.92)
		_layer("SnowCurtainFar", snow_curtain_texture(), Color(snow.r, snow.g, snow.b, 0.20), false, Vector2(120.0, 16.0), 5.5, -38.0, 40.0, 0.86, 1.6)
		_layer("NearRange", range_texture(for_chapter, 1931, 0.16, 0.50, 5), Color.WHITE, false, Vector2(120.0, 17.0), 5.0, -33.0, 48.0, 0.84)
		_layer("SnowCurtainNear", snow_curtain_texture(), Color(snow.r, snow.g, snow.b, 0.16), false, Vector2(110.0, 11.0), 3.0, -24.0, 28.0, 0.72, 2.6)
	elif for_chapter == 2:
		_layer("SeaDeep", sea_deep_texture(), Color.WHITE, false, Vector2(130.0, 22.0), 6.0, -40.0, 52.0, 0.90, 0.0, 0.12)
		_layer("CavernArches", cavern_arches_texture(), Color.WHITE, false, Vector2(120.0, 24.0), 7.0, -30.0, 40.0, 0.80)
		# light off the water, on the stone behind the walking lane and never on the lane itself
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.albedo_texture = caustics_texture()
		var light: Color = SEA["light"]
		cmat.albedo_color = Color(light.r, light.g, light.b, 0.13)
		cmat.texture_repeat = true
		cmat.uv1_scale = Vector3(60.0 / 2.4, 1.0, 1.0)
		var plane := PlaneMesh.new()
		plane.size = Vector2(60.0, 2.4)
		plane.material = cmat
		caustics = MeshInstance3D.new()
		caustics.name = "Caustics"
		caustics.mesh = plane
		caustics.position = Vector3(0.0, 0.045, -2.6)
		caustics.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(caustics)


## Per-frame update: keeps every layer in front of the camera and slides its picture.
func advance(delta: float, cam_x: float, indoor: bool, gust: float) -> void:
	_time += delta
	# inside the Chapter I ruins the sky is shut out; the sea-cavern and the rim are always open
	visible = not (chapter == 1 and indoor)
	if not visible:
		return
	for layer in layers:
		var node := layer["node"] as MeshInstance3D
		var mat := layer["mat"] as StandardMaterial3D
		node.position.x = cam_x
		var tile_m: float = layer["tile_m"]
		var slide: float = cam_x * (1.0 - float(layer["parallax"])) + _time * float(layer["drift"]) * (1.0 + gust * 3.0)
		mat.uv1_offset.x = fposmod(slide / tile_m, 1.0)
		var shimmer: float = layer["shimmer"]
		if shimmer > 0.0:
			mat.albedo_color.a = float(layer["alpha"]) * (1.0 - shimmer + shimmer * (0.5 + 0.5 * sin(_time * 0.37 + float(layer["tile_m"]))))
	if caustics and is_instance_valid(caustics):
		caustics.position.x = cam_x
		var cm := (caustics.mesh as PlaneMesh).material as StandardMaterial3D
		# pinned to the stone as the camera passes, and creeping as the water moves
		cm.uv1_offset = Vector3(fposmod(cam_x / 2.4 + _time * 0.035, 1.0), fposmod(_time * 0.022, 1.0), 0.0)
