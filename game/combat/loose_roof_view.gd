class_name LooseRoofView
extends RefCounted
## What lies on the floor where the roof is loose (LooseRoof), before anything falls: the shade of what hangs there, stones that came down, and the little heap
## under the dust that still trickles (that is the 3D picture's, Crumbs3D). While it comes down, the leader's falling pillar is drawn, its own circle and
## stones; then rubble lies there until it hangs anew. PROVISIONAL (by eye), drawn by code.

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
## The rubble's, which has to stand out of a floor of broken slabs: more stones, greyer and larger, on the dark that hung over them, and in the wide dungeon,
## whose floor is seen from lower, drawn taller.
const RUBBLE_BIG: int = 9
const RUBBLE_HEAP: Vector2 = Vector2(17.0, 11.0)
const RUBBLE: Array[Color] = [Color8(0x57, 0x53, 0x52), Color8(0xa3, 0x9e, 0x97), Color8(0xe2, 0xdd, 0xd2)]
const RUBBLE_TALL: float = 1.7
## Where the picture is of whole dots, the stones are not painted on the floor but lie there (Burst3D.LIES), by the cells of their sheet: the large ones, the middling,
## the crumbs, the heap. Nothing of it is in anyone's way: its middle is free, and of the large ones there are two, far out. Six large ones about the middle were taken for
## a heap one cannot cross. PROVISIONAL (by eye).
const LARGE: int = 3
const MIDDLING: int = 2
const CRUMBS: int = 2

static var _pieces: Dictionary[Vector3i, PackedVector3Array] = {}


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
		_paint(s, d, c)
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, HALF * 2, HALF * 2)
		s.position = LooseRoof.middle(c)
		s.light_mask = Config.LIGHT_LAYER_WORLD
		s.set_meta(&"site", c)
		on.add_child(s)


## Both its pictures, side by side.
static func _paint(s: Sprite2D, d: WorldData, c: Vector2i) -> void:
	var linear: bool = DungeonSet.of(d.size) == DungeonSet.WIDE
	var stones: bool = not Burst3D.draws()
	var both: Image = Image.create_empty(HALF * 4, HALF * 2, false, Image.FORMAT_RGBA8)
	both.blit_rect(picture(c, linear, false, stones), Rect2i(0, 0, HALF * 2, HALF * 2), Vector2i.ZERO)
	both.blit_rect(picture(c, linear, true, stones), Rect2i(0, 0, HALF * 2, HALF * 2), Vector2i(HALF * 2, 0))
	s.texture = ImageTexture.create_from_image(both)
	s.set_meta(&"stones", stones)


## Something may have been built on one, or it came down (`roof`; null: nothing ever does).
static func look(on: Node2D, d: WorldData, roof: LooseRoof) -> void:
	for s: Node in on.get_children():
		if s is Sprite2D:
			var c: Vector2i = s.get_meta(&"site")
			(s as Sprite2D).visible = LooseRoof.bare(d, c)
			(s as Sprite2D).region_rect.position.x = HALF * 2.0 if lies(roof, c) else 0.0
			var painted: bool = s.get_meta(&"stones", Burst3D.draws())
			if painted == Burst3D.draws():  # it was laid for another look
				_paint(s as Sprite2D, d, c)


## Whether what hung over `site` lies there.
static func lies(roof: LooseRoof, site: Vector2i) -> bool:
	return roof != null and roof.age(site) >= Config.ROOF_WARN_TICKS


## What lies at `site` (`fallen`: once it came down): of each where, px from its middle, and its cell of the sheet. Those at the back of the picture first: one is
## drawn before another by that alone.
static func pieces(site: Vector2i, fallen: bool) -> PackedVector3Array:
	var key: Vector3i = Vector3i(site.x, site.y, int(fallen))
	if not _pieces.has(key):
		if _pieces.size() > 64:
			_pieces.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash([site.x, site.y, 992])
		var out: PackedVector3Array = [Vector3(0.0, 0.0, LARGE + MIDDLING + CRUMBS)]
		var turn: float = rng.randf() * TAU
		var large: int = 2 if fallen else 0
		var middling: int = 6 if fallen else 4
		for i: int in large + middling + (14 if fallen else 7):
			var far: float = rng.randf_range(24.0, 29.0) if i < large else rng.randf_range(21.0, 29.0) if i < large + middling else rng.randf_range(8.0 if fallen else 17.0, HALF - 4.0)
			var at: Vector2 = Vector2.from_angle(turn + i * 2.4 + rng.randf_range(-0.3, 0.3)) * far
			var cell: int = i % LARGE if i < large else LARGE + i % MIDDLING if i < large + middling else LARGE + MIDDLING + i % CRUMBS
			out.append(Vector3(at.x, at.y, cell))
		var by_depth: Array = Array(out)
		by_depth.sort_custom(func(a: Vector3, b: Vector3) -> bool: return MapCam.MA.in_picture(Vector2(a.x, a.y)).y < MapCam.MA.in_picture(Vector2(b.x, b.y)).y)
		_pieces[key] = PackedVector3Array(by_depth)
	return _pieces[key]


## The falls of which more is to be seen than the rubble.
static func moving(roof: LooseRoof) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if roof != null:
		for site: Vector2i in roof.falls:
			if roof.age(site) < Config.ROOF_WARN_TICKS + BossFight.DEBRIS_SHOW_TICKS:
				out.append(site)
	return out


## The fall at `site` as one of the leader's pillars coming down there: what draws those draws it.
static func _as_pillar(site: Vector2i, left: int) -> BossFight.Pillar:
	var p: BossFight.Pillar = BossFight.Pillar.new()
	p.tile = site
	p.falling = ceili(left * Config.BOSS_PILLARS["telegraph_ticks"] / Config.ROOF_WARN_TICKS)
	p.fall_radius = LooseRoof.radius_px()
	return p


## Those on their way down, each as draw_falls has it.
static func falling(roof: LooseRoof) -> Array[BossFight.Pillar]:
	var out: Array[BossFight.Pillar] = []
	for site: Vector2i in moving(roof):
		if roof.left(site) > 0:
			out.append(_as_pillar(site, roof.left(site)))
	return out


## Those that came down, while their dust rolls.
static func landed(roof: LooseRoof) -> Array[BossFight.Debris]:
	var out: Array[BossFight.Debris] = []
	for site: Vector2i in moving(roof):
		if roof.left(site) == 0:
			var d: BossFight.Debris = BossFight.Debris.new()
			d.pos = LooseRoof.middle(site)
			d.radius = LooseRoof.radius_px()
			d.age = roof.age(site) - Config.ROOF_WARN_TICKS
			out.append(d)
	return out


## On the floor: the circle it comes down on (`warns`: nobody else draws the warnings), then the dust rolling out of it.
static func draw_falls(ci: CanvasItem, roof: LooseRoof, warns: bool) -> void:
	for site: Vector2i in moving(roof):
		var left: int = roof.left(site)
		if left > 0 and warns:
			LeaderArt.fall_dust(ci, _as_pillar(site, left))
			LeaderArt.warn_fall(ci, _as_pillar(site, left))
	for d: BossFight.Debris in landed(roof):
		LeaderArt.draw_debris(ci, d)


## Over the figures: the stones on their way.
static func draw_stones(ci: CanvasItem, roof: LooseRoof) -> void:
	for site: Vector2i in moving(roof):
		if roof.left(site) > 0:
			LeaderArt.draw_rocks(ci, _as_pillar(site, roof.left(site)), roof.age(site))


## `linear`: for a floor that mixes its drawings in as light (laid.gdshader, the wide dungeon's), where the same alpha darkens far less.
## `fallen`: after it came down, the rubble. Without `stones` only the dark of it and the grains.
static func picture(site: Vector2i, linear: bool, fallen: bool = false, stones: bool = true) -> Image:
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
				img.set_pixel(x, y, Color(SHADE, _dark(SHADE_IN if at.length() < edge - 6.0 and not fallen else SHADE_OUT, linear)))
			var heap: float = (at / (RUBBLE_HEAP if fallen else HEAP)).length() + 0.16 * sin(a * 4.0 + turn)
			if heap < 1.0 and stones:
				img.set_pixel(x, y, DUST[2 if heap < 0.42 and at.y < 1.0 and not fallen else 1 if heap < 0.78 else 0])
			elif heap >= 1.0 and heap < 2.6 and rng.randf() < 0.3 * (2.6 - heap) / 1.6:
				img.set_pixel(x, y, DUST[0])
	if not stones:
		return img
	if fallen:
		_rubble(img, linear, rng)
		return img
	for i: int in BIG + SMALL:
		var big: bool = i < BIG
		var way: float = turn + (TAU * i / BIG + rng.randf_range(-0.4, 0.4) if big else rng.randf() * TAU)
		_stone(img, Vector2.from_angle(way) * (rng.randf_range(15.0, 25.0) if big else rng.randf_range(10.0, HALF - 4.0)),
			rng.randi_range(5, 8) if big else rng.randi_range(2, 3), Color(FOOT, _dark(FOOT.a, linear)), rng)
	return img


## Those at the back first: one lies before another.
static func _rubble(img: Image, linear: bool, rng: RandomNumberGenerator) -> void:
	var stones: Array[Vector3] = []  # where, how wide
	for i: int in RUBBLE_BIG + SMALL:
		var big: bool = i < RUBBLE_BIG
		var way: Vector2 = Vector2.from_angle(TAU * i / (RUBBLE_BIG if big else SMALL) * 2.0 + rng.randf_range(-0.4, 0.4))
		var at: Vector2 = way * (rng.randf_range(3.0, 11.0) if i % 2 == 0 else rng.randf_range(12.0, 20.0)) if big else way * rng.randf_range(14.0, HALF - 5.0)
		stones.append(Vector3(at.y, at.x, rng.randi_range(8, 12) if big else rng.randi_range(3, 4)))
	stones.sort()
	for s: Vector3 in stones:
		_stone(img, Vector2(s.y - s.z / 2.0, s.x + 3.0), int(s.z), Color(FOOT, _dark(FOOT.a, linear)), rng, RUBBLE, RUBBLE_TALL if linear else 1.0)


## A stone `wide` px wide whose foot is at `at`, with its shadow beside it.
static func _stone(img: Image, at: Vector2, wide: int, foot: Color, rng: RandomNumberGenerator, tones: Array[Color] = STONE, tall: float = 1.0) -> void:
	var high: int = roundi(maxi(wide - rng.randi_range(1, 2), 2) * tall)
	for y: int in high + 1:
		for x: int in wide + 2:
			var cut: bool = wide > 4 and mini(x, wide - 1 - x) + mini(y, high - 1 - y) < (2 if wide > 8 else 1)
			if x < wide and y < high and not cut:
				var tone: int = 2 if y < maxi(high / 3, 1) and x < wide - 1 else 0 if y >= high - maxi(high / 3, 1) and wide > 2 else 1
				_put(img, at + Vector2(x, y - high), tones[tone])
			elif y > 0 and (y == high or x >= wide) and x > 0:
				_put(img, at + Vector2(x, y - high), foot)


static func _dark(a: float, linear: bool) -> float:
	return 1.0 - pow(1.0 - a, LINEAR) if linear else a


static func _put(img: Image, at: Vector2, c: Color) -> void:
	var p: Vector2i = Vector2i(at.floor()) + Vector2i(HALF, HALF)
	if Rect2i(0, 0, HALF * 2, HALF * 2).has_point(p):
		img.set_pixelv(p, c if c.a >= 1.0 else img.get_pixelv(p).blend(c))
