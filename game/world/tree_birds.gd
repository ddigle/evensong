class_name TreeBirds
extends RefCounted
## The sparrows in the trees (docs/design/life.md "발굴", ○ by the lead): some trees of a day have a few in their crown, and the first blow of an axe sends them
## off to the nearest herb or mushroom nobody has picked, where they come down (Wild3D). Whoever fells trees sees where something stands, and goes there or goes
## on felling. They mean what those of the fields and of midday mean (NoonFlock): something is there. They bring nothing and take nothing.
## Pure, from the map, the seed and the day: nothing is saved and nothing sent. Which trees, and where to, is the same on every machine; how many birds there are
## and how they sit is each one's own.

## PROVISIONAL (○, by count over 200 seeds): of a hundred trees so many are drawn on a day; one of them has birds only while it has somewhere to send them.
const SHARE: int = 12
## How far off that is (tiles): not so near that he sees it himself and they would be up again at once (Wild3D.SHY), nor out of a walk of some five seconds.
const NEAR: float = 6.0
const FAR: float = 22.0
const NOWHERE: Vector2i = Vector2i(-1, -1)


## Whether the tree on tile `c` is one of day `day`'s in world `world_seed`.
static func drawn(world_seed: int, day: int, c: Vector2i) -> bool:
	return posmod(hash([world_seed, day, c.x, c.y, Config.WILD_SALT, "tree"]), 100) < SHARE


## The trees of surface `data` that have birds on day `day`, each with the tile it sends them to.
static func there(data: WorldData, day: int) -> Dictionary[Vector2i, Vector2i]:
	var out: Dictionary[Vector2i, Vector2i] = {}
	if data == null or data.map_id != Config.MAP_SURFACE:
		return out
	var trees: Array[Vector2i] = _cells(data, WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TREE).filter(func(c: Vector2i) -> bool: return drawn(data.world_seed, day, c))
	if trees.is_empty():
		return out
	var stands: Array[Vector2i] = things(data)
	for c: Vector2i in trees:
		var to: Vector2i = lead(stands, c)
		if to != NOWHERE:
			out[c] = to
	return out


## The herbs and mushrooms of `data` that can be picked, on clean ground.
static func things(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id: StringName in Config.GATHER_ON_GRASS:
		if NoonFlock.KEPT.has(WildGrowth.family(id)):
			out.append_array(_cells(data, WorldData.Layer.VEGETATION, WorldItems.value_of(id)))
	return out.filter(func(c: Vector2i) -> bool: return not Purify.is_corrupted(data, c))


## Whether one of them stands on tile `c` still.
static func is_thing(data: WorldData, c: Vector2i) -> bool:
	return NoonFlock.KEPT.has(WildGrowth.family(WorldItems.gatherable_at(data, c)))


## Where the tree on tile `c` sends its birds: the nearest of `stands` that is neither too near nor too far (of two as near the northern, then the western one).
static func lead(stands: Array[Vector2i], c: Vector2i) -> Vector2i:
	var best: Vector2i = NOWHERE
	var least: int = floori(FAR * FAR) + 1
	for to: Vector2i in stands:
		var off: int = (to - c).length_squared()
		if off < NEAR * NEAR or off > least:
			continue
		if off < least or to.y < best.y or to.y == best.y and to.x < best.x:
			least = off
			best = to
	return best


static func _cells(data: WorldData, layer: WorldData.Layer, value: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var grid: PackedByteArray = data.layers[layer]
	var i: int = grid.find(value)
	while i >= 0:
		out.append(Vector2i(i % data.size.x, i / data.size.x))
		i = grid.find(value, i + 1)
	return out
