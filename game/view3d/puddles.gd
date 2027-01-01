class_name Puddles
extends RefCounted
## Where rain stands on the land of a picture in whole dots, for what asks at one place (Weather3D.wade), as puddle.gdshaderinc draws it; and where it may in the river
## village (town/laid.gdshader): on its level ground alone, not on paving or planks, beside the water, in a bed of tilled soil or where a house is to rise.

const LEVEL: float = 0.02  ## units the ground of a cell may rise or fall, half a cell round it as well. PROVISIONAL (the lawns are flat; the ramps are not)
const ROUND: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.5, 0.5)]
const EDGE: float = 4.0  ## cells from the village's edge on which its puddles become those of the open land, which there is under it. PROVISIONAL

## puddle.gdshaderinc's numbers, and town/laid.gdshader's `barred` (tests/test_ma_weather.gd reads them in their text).
const WIDE: Vector2 = Vector2(210.0, 270.0)
const TURN: Vector2 = Vector2(0.5234, 0.8521)
const FINE: float = 0.14
const FINE_PX: float = 41.0
const CRUMB: float = 0.04
const STANDS: Vector2 = Vector2(1.06, 0.72)
static var _noise: Image


## Whether water stands at world px `px` of `data`'s land, `damp` being Weather's. `map`: the picture of bars(); null where
## the village's land is not drawn, and the water stands in its place as on the open land. (What is drawn on the ground and hides the water, a pool of theirs, does not count.)
static func stands(data: WorldData, px: Vector2, damp: float, map: Image) -> bool:
	var c: Vector2i = Vector2i((px / Config.TILE).floor())
	if damp <= 0.0 or data.map_id != Config.MAP_SURFACE or not data.in_bounds(c) or data.has_floor_piece(c) or data.terrain_at(c) == Terrain.SOIL:
		return false
	var village: Rect2i = Village.rect(data)
	var less: float = 0.0
	if map != null and village.has_point(c):
		var b: Color = _between(px / Config.TILE - Vector2(village.position) - Vector2(0.5, 0.5), map, false)
		less = maxf(b.r - 0.35, 0.0) + 0.45 * b.g - 0.1 * b.b
	var turned: Vector2 = Vector2(px.x * TURN.x - px.y * TURN.y, px.x * TURN.y + px.y * TURN.x)
	var wide: float = 0.5 * _noise_at(px / WIDE.x + Vector2(0.31, 0.07)) + 0.5 * _noise_at(turned / WIDE.y + Vector2(0.6, 0.0)) - lerpf(STANDS.x, STANDS.y, damp) - less
	var fine: float = FINE * _noise_at(Vector2(px.x * TURN.x + px.y * TURN.y, px.y * TURN.x - px.x * TURN.y) / FINE_PX)
	return minf(wide + CRUMB, wide + fine) >= 0.0


## The shaders' cloud_noise at `uv`.
static func _noise_at(uv: Vector2) -> float:
	if _noise == null:
		_noise = (load("res://art/fable/cloud_noise_f01.png") as Texture2D).get_image()
	return _between(uv * Vector2(_noise.get_size()) - Vector2(0.5, 0.5), _noise, true).r


## The four texels round `at` of `of`, as a linear sampler mixes them; past its edge it begins anew (`again`), or stays as it was there.
static func _between(at: Vector2, of: Image, again: bool) -> Color:
	var c: Vector2i = Vector2i(at.floor())
	var f: Vector2 = at - Vector2(c)
	var size: Vector2i = of.get_size()
	var four: Array[Color] = []
	for side: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE] as Array[Vector2i]:
		var t: Vector2i = c + side
		var inside: Vector2i = Vector2i(posmod(t.x, size.x), posmod(t.y, size.y)) if again else t.clamp(Vector2i.ZERO, size - Vector2i.ONE)
		four.append(of.get_pixelv(inside))
	return four[0].lerp(four[1], f.x).lerp(four[2].lerp(four[3], f.x), f.y)


## A texel a cell of the village. R: 1 where none stands; G: how much of the cells round it has none; B: 0 at the village's edge, 1 inside; A: 1 where the land is stone or planks. Null for no river village.
static func bars(data: WorldData) -> Image:
	var l: Village.Layout = Village.layout_of(data)
	if l == null or l.land == null:
		return null
	var wet: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in l.water:
		for j: int in range(-1, 2):
			for i: int in range(-1, 2):
				wet[c + Vector2i(i, j)] = true
	var free: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in l.floor_cells:
		if not l.trodden.has(c) and not l.plot_at.has(c) and not l.soil.has(c) and not wet.has(c) and _level(l.land, c):
			free[c] = true
	var img: Image = Image.create_empty(l.size.x, l.size.y, false, Image.FORMAT_RGBA8)
	for y: int in l.size.y:
		for x: int in l.size.x:
			var c: Vector2i = Vector2i(x, y)
			var barred: int = 0
			for j: int in range(-1, 2):
				for i: int in range(-1, 2):
					barred += int(not free.has((c + Vector2i(i, j)).clamp(Vector2i.ZERO, l.size - Vector2i.ONE)))
			var inside: int = mini(mini(x, y), mini(l.size.x - 1 - x, l.size.y - 1 - y))
			img.set_pixel(x, y, Color(0.0 if free.has(c) else 1.0, barred / 9.0, clampf(inside / EDGE, 0.0, 1.0), float(l.trodden.has(c))))
	return img


static func _level(land: VillageLand, c: Vector2i) -> bool:
	var least: float = INF
	var most: float = -INF
	for at: Vector2 in ROUND:
		var h: float = land.height_at((Vector2(c) + at * 2.0 - Vector2(0.5, 0.5)) * Config.TILE)
		least = minf(least, h)
		most = maxf(most, h)
	return most - least <= LEVEL
