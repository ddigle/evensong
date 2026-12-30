class_name LooseRoofView
extends RefCounted
## What lies on the floor where the roof is loose (LooseRoof), before anything falls: the shade of what hangs there, stones that came down, and the little heap
## under the dust that still trickles (that is the 3D picture's, Crumbs3D). PROVISIONAL (by eye), drawn by code.

const HALF: int = 34  # px: the picture reaches so far from its middle
const SHADE: Color = Color(0.04, 0.03, 0.05)
const SHADE_IN: float = 0.5
const SHADE_OUT: float = 0.26
const DUST: Array[Color] = [Color8(0x9c, 0x8c, 0x70), Color8(0xd0, 0xbe, 0x99), Color8(0xf6, 0xe9, 0xc8)]  # the heap: its foot, itself, its top
const FOOT: Color = Color(0.09, 0.07, 0.07, 0.72)
const LINEAR: float = 2.2
const STONE: Array[Color] = [Color8(0x4a, 0x42, 0x3d), Color8(0x83, 0x78, 0x6b), Color8(0xb9, 0xac, 0x98)]  # its underside, itself, where the light falls on it
const BIG: int = 5
const SMALL: int = 13
const HEAP: Vector2 = Vector2(9.0, 5.5)


## The places of the map `d` (none but in the first dungeon).
static func sites(d: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if d.map_id == Config.MAP_DUNGEON:
		out = LooseRoof.sites(d.world_seed, d.size)
	return out


## Lays them on `on`, which is lit like the floor.
static func lay(on: Node2D, d: WorldData) -> void:
	for c: Vector2i in sites(d):
		var s: Sprite2D = Sprite2D.new()
		s.texture = ImageTexture.create_from_image(picture(c, DungeonSet.of(d.size) == DungeonSet.WIDE))
		s.position = LooseRoof.middle(c)
		s.light_mask = Config.LIGHT_LAYER_WORLD
		s.set_meta(&"site", c)
		on.add_child(s)


## Something may have been built on one.
static func look(on: Node2D, d: WorldData) -> void:
	for s: Node in on.get_children():
		if s is Sprite2D:
			var c: Vector2i = s.get_meta(&"site")
			(s as Sprite2D).visible = LooseRoof.bare(d, c)


## `linear`: for a floor that mixes its drawings in as light (laid.gdshader, the wide dungeon's), where the same alpha darkens far less.
static func picture(site: Vector2i, linear: bool) -> Image:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([site.x, site.y, 991])
	var img: Image = Image.create_empty(HALF * 2, HALF * 2, false, Image.FORMAT_RGBA8)
	var turn: float = rng.randf() * TAU
	for y: int in HALF * 2:
		for x: int in HALF * 2:
			var at: Vector2 = Vector2(x + 0.5 - HALF, y + 0.5 - HALF)
			var a: float = at.angle()
			var edge: float = 25.0 * (1.0 + 0.13 * sin(a * 3.0 + turn) + 0.09 * sin(a * 5.0 - turn * 2.0))
			if at.length() < edge:
				img.set_pixel(x, y, Color(SHADE, _dark(SHADE_IN if at.length() < edge - 6.0 else SHADE_OUT, linear)))
			var heap: float = (at / HEAP).length() + 0.16 * sin(a * 4.0 + turn)
			if heap < 1.0:
				img.set_pixel(x, y, DUST[2 if heap < 0.42 and at.y < 1.0 else 1 if heap < 0.78 else 0])
			elif heap < 2.6 and rng.randf() < 0.3 * (2.6 - heap) / 1.6:
				img.set_pixel(x, y, DUST[0])
	for i: int in BIG + SMALL:
		var big: bool = i < BIG
		var way: float = turn + (TAU * i / BIG + rng.randf_range(-0.4, 0.4) if big else rng.randf() * TAU)
		_stone(img, Vector2.from_angle(way) * (rng.randf_range(15.0, 25.0) if big else rng.randf_range(10.0, HALF - 4.0)),
			rng.randi_range(5, 8) if big else rng.randi_range(2, 3), Color(FOOT, _dark(FOOT.a, linear)), rng)
	return img


## A stone `wide` px wide whose foot is at `at`, with its shadow beside it.
static func _stone(img: Image, at: Vector2, wide: int, foot: Color, rng: RandomNumberGenerator) -> void:
	var high: int = maxi(wide - rng.randi_range(1, 2), 2)
	for y: int in high + 1:
		for x: int in wide + 2:
			var cut: bool = wide > 4 and (x == 0 or x == wide - 1) and (y == 0 or y == high - 1)
			if x < wide and y < high and not cut:
				var tone: int = 2 if y < maxi(high / 3, 1) and x < wide - 1 else 0 if y >= high - maxi(high / 3, 1) and wide > 2 else 1
				_put(img, at + Vector2(x, y - high), STONE[tone])
			elif y > 0 and (y == high or x >= wide) and x > 0:
				_put(img, at + Vector2(x, y - high), foot)


static func _dark(a: float, linear: bool) -> float:
	return 1.0 - pow(1.0 - a, LINEAR) if linear else a


static func _put(img: Image, at: Vector2, c: Color) -> void:
	var p: Vector2i = Vector2i(at.floor()) + Vector2i(HALF, HALF)
	if Rect2i(0, 0, HALF * 2, HALF * 2).has_point(p):
		img.set_pixelv(p, c if c.a >= 1.0 else img.get_pixelv(p).blend(c))
