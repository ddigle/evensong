class_name LooseRoofView
extends RefCounted
## What lies on the floor where the roof is loose (LooseRoof), before anything falls: the shade of what hangs there, the star a stone once struck into the floor,
## crumbs and pale new dust. What still trickles down is the 3D picture's (Crumbs3D). PROVISIONAL (by eye), drawn by code.

const HALF: int = 34  # px: the picture reaches so far from its middle
const SHADE: Color = Color(0.05, 0.04, 0.05, 0.42)
const CRACK: Color = Color8(0x1c, 0x17, 0x17)
const DUST: Color = Color8(0xc4, 0xb6, 0x9e)
const STONE: Array[Color] = [Color8(0x3a, 0x33, 0x30), Color8(0x7d, 0x72, 0x66), Color8(0xb3, 0xa6, 0x92)]  # its foot, itself, where the light falls on it
const STONES: int = 17
const CRACKS: int = 6


static func picture(site: Vector2i) -> Image:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([site.x, site.y, 991])
	var img: Image = Image.create_empty(HALF * 2, HALF * 2, false, Image.FORMAT_RGBA8)
	var lumps: Array[Vector3] = []
	for i: int in 5:
		var off: Vector2 = Vector2.from_angle(TAU * (i + rng.randf() * 0.5) / 5.0) * rng.randf_range(6.0, 14.0)
		lumps.append(Vector3(off.x, off.y, rng.randf_range(7.0, 12.0)))
	for y: int in HALF * 2:
		for x: int in HALF * 2:
			var at: Vector2 = Vector2(x + 0.5 - HALF, y + 0.5 - HALF)
			if lumps.any(func(l: Vector3) -> bool: return at.distance_to(Vector2(l.x, l.y)) < l.z):
				img.set_pixel(x, y, SHADE)
			var thick: float = pow(maxf(1.0 - at.length() / HALF, 0.0), 1.2) * 0.62
			if rng.randf() < thick:
				img.set_pixel(x, y, Color(DUST, 0.62))
	for i: int in CRACKS:
		var way: float = TAU * (i + rng.randf_range(-0.25, 0.25)) / CRACKS
		var p: Vector2 = Vector2.ZERO
		for k: int in rng.randi_range(9, 20):
			_put(img, p, CRACK)
			if k < 5:
				_put(img, p + Vector2(0, 1), CRACK)
			p += Vector2.from_angle(way)
			way += rng.randf_range(-0.45, 0.45)
	for i: int in STONES:
		var far: float = sqrt(rng.randf()) * (HALF - 7.0)
		var big: int = 2 + int(rng.randf() < 0.55) + 2 * int(i < 4)
		_stone(img, Vector2.from_angle(rng.randf() * TAU) * far, big, rng)
	return img


## A stone `big` px wide whose foot is at `at`.
static func _stone(img: Image, at: Vector2, big: int, rng: RandomNumberGenerator) -> void:
	var high: int = maxi(big - 1, 2)
	for y: int in high + 1:
		for x: int in big + 1:
			var corner: bool = (x == 0 or x == big - 1) and (y == 0 or y == high - 1) and big > 3
			if y == high or x == big:
				if not (x == 0 or (x == big and y == 0)):
					_put(img, at + Vector2(x, y - high), Color(CRACK, 0.75))
			elif not corner:
				var tone: int = 2 if y == 0 or (x == 0 and y < high - 1) else 0 if y == high - 1 and big > 2 else 1
				_put(img, at + Vector2(x, y - high), STONE[1 if tone == 2 and rng.randf() < 0.2 else tone])


static func _put(img: Image, at: Vector2, c: Color) -> void:
	var p: Vector2i = Vector2i(at.floor()) + Vector2i(HALF, HALF)
	if Rect2i(0, 0, HALF * 2, HALF * 2).has_point(p):
		img.set_pixelv(p, c if c.a >= 1.0 else img.get_pixelv(p).blend(c))
