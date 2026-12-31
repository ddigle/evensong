class_name CrystalLight
extends RefCounted
## An element's crystal that lies beside a lamp somebody has put down gives that lamp's light its colour, until it is picked up (docs/design/art.md).
## A picture only: the light's reach, its energy and what it keeps safe stay as they were, and there is no light more.
## What the first part of this file says is read from the world's data alone; FixtureView colours the lights and the flames by it.

## The lamps that take a colour: the ones a player puts down (a wall's in the dungeons, the village's post, an altar and a shrine never do).
const LAMPS: Array[int] = [WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_TORCH]
## PROVISIONAL, all of these (by eye). REACH: tiles between the two, corners too. COLOURS: fire well on the red side of the heretics' orange
## (Config.HERETIC_FIRE_LIGHT_COLOR) and with hardly any blue in it, so that it is not the pink of a blow to come (warn.gdshader); earth with blue
## in its green. FIELD: the same ones above ground, over 1 where the green and yellow field gives little of a colour back. SEC: how long the
## light takes to change.
const REACH: int = 1
const COLOURS: Dictionary[StringName, Color] = {&"crystal_fire": Color(1.2, 0.33, 0.14), &"crystal_ice": Color(0.32, 0.64, 1.4),
	&"crystal_earth": Color(0.22, 0.95, 0.66)}
const FIELD: Dictionary[StringName, Color] = {&"crystal_fire": Color(1.7, 0.40, 0.16), &"crystal_ice": Color(0.30, 0.68, 2.3),
	&"crystal_earth": Color(0.12, 0.92, 1.0)}
const SEC: float = 0.6
## The hottest of the flame: warm in the red one, for red and white make the pink of a blow to come.
const CORES: Dictionary[StringName, Color] = {&"crystal_fire": Color(1.0, 0.86, 0.46), &"crystal_ice": Color(0.86, 0.97, 1.0),
	&"crystal_earth": Color(0.84, 1.0, 0.92)}
## Set on a lamp's node: the crystal its solid's pane shines like (&"": its own; solid.gdshader).
const GLASS: StringName = &"glass"
## In the crystal's place: the lamp is out, its pane is dark. PROVISIONAL, by eye: what is left of its shine.
const OUT: StringName = &"out"
const OUT_PANE: Color = Color(0.16, 0.15, 0.17)

static var _flames: Dictionary[Array, ImageTexture] = {}


static func is_lamp(data: WorldData, c: Vector2i) -> bool:
	return LAMPS.has(data.get_value(WorldData.Layer.PLACEABLE, c))


## Whether `d` is a crystal that lies in the open (one in a death bag is not seen, and colours nothing).
static func shines(data: WorldData, d: WorldData.Drop) -> bool:
	return COLOURS.has(d.item) and data.get_value(WorldData.Layer.PLACEABLE, d.cell()) != WorldData.PLACEABLE_BAG


## The drop whose crystal colours the lamp on tile `c`: the nearest (beside before cornerwise), of two as near the one put down last. Null: none.
static func of_lamp(data: WorldData, c: Vector2i) -> WorldData.Drop:
	var best: WorldData.Drop = null
	var best_far: int = 0
	if not is_lamp(data, c):
		return null
	for id: int in data.drops:
		var d: WorldData.Drop = data.drops[id]
		if not COLOURS.has(d.item):
			continue
		var off: Vector2i = (d.cell() - c).abs()
		if maxi(off.x, off.y) > REACH or not shines(data, d):
			continue
		var far: int = off.x + off.y
		if best == null or far < best_far or far == best_far and d.id > best.id:
			best = d
			best_far = far
	return best


## Whether drop `d` is a crystal lying by a lamp (what tidies the ground may leave these to the last).
static func by_lamp(data: WorldData, d: WorldData.Drop) -> bool:
	if not shines(data, d):
		return false
	for c: Vector2i in around(d.cell()):
		if is_lamp(data, c):
			return true
	return false


## The tiles within REACH of `c`, itself too.
static func around(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(-REACH, REACH + 1):
		for x: int in range(-REACH, REACH + 1):
			out.append(c + Vector2i(x, y))
	return out


## What the light of a lamp of `data`'s map is with crystal `item` by it.
static func light(data: WorldData, item: StringName) -> Color:
	return FIELD[item] if data.map_id == Config.MAP_SURFACE else COLOURS[item]


## The hue of `item`'s light at full strength (black: no crystal's).
static func hue(item: StringName) -> Color:
	if item == OUT:
		return OUT_PANE
	if not COLOURS.has(item):
		return Color.BLACK
	var c: Color = COLOURS[item]
	var most: float = maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / most, c.g / most, c.b / most)


static func core(item: StringName) -> Color:
	return OUT_PANE if item == OUT else CORES.get(item, Color.WHITE)


## Picture `tex` of a flame or a lit pane in `item`'s hue: every px as bright as it was, and as pale.
static func flame(tex: Texture2D, item: StringName) -> Texture2D:
	if not COLOURS.has(item):
		return tex
	var key: Array = [tex, item]
	if not _flames.has(key):
		var to: Color = hue(item)
		var im: Image = LightGen.to_rgba8(tex.get_image())
		for y: int in im.get_height():
			for x: int in im.get_width():
				var c: Color = im.get_pixel(x, y)
				if c.a > 0.0:
					var lit: Color = core(item).lerp(to, c.s) * c.v
					im.set_pixel(x, y, Color(lit, c.a))
		_flames[key] = ImageTexture.create_from_image(im)
	return _flames[key]
