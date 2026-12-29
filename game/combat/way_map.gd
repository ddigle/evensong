class_name WayMap
extends RefCounted
## The way to one tile from every tile round it (Arena._way_back: heretics that lost their march). It grows outward from that tile, some tiles a
## tick, so that none of a wave dragged far off costs a whole search in one tick, and all of them share the one.

var root: Vector2i
var key: int  ## Arena.dungeon_terrain_key when it was begun
var safe: SafeZone  ## the light it keeps out of (null: none)
var asked: bool = true  ## somebody waits for it
var rest: int = 0  ## ticks since somebody did
var _next: Dictionary[Vector2i, Vector2i] = {}
var _queue: Array[Vector2i] = []
var _i: int = 0


func _init(to: Vector2i, terrain: int, light: SafeZone = null) -> void:
	root = to
	safe = light
	key = terrain
	_next[to] = to
	_queue.append(to)


## Looks at up to `tiles` tiles more; how many it did.
func grow(data: WorldData, tiles: int) -> int:
	for k: int in tiles:
		if done():
			return k
		var c: Vector2i = _queue[_i]
		_i += 1
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not _next.has(n) and data.in_bounds(n) and Movement.can_stand(data, middle_of(n)) and Movement.passes(data, n, c) \
				and (safe == null or Combat.box_outside_light(data, safe, middle_of(n))):
				_next[n] = c
				_queue.append(n)
	return tiles


## How many tiles it has looked at.
func looked() -> int:
	return _i


## Whether it grows no more: all there is, or Config.MARCH_MAP_TILES.
func done() -> bool:
	return _i >= mini(_queue.size(), Config.MARCH_MAP_TILES)


## The first tile of the way from the feet at `pos`: their own, or beside one whose middle is blocked the next. (-1, -1): not reached (yet).
func first(data: WorldData, pos: Vector2) -> Vector2i:
	var c: Vector2i = Vector2i((pos / Config.TILE).floor())
	if _next.has(c):
		return c
	for d: Vector2i in DungeonGen.STEPS:
		if _next.has(c + d) and Movement.passes(data, c, c + d, true):
			return c + d
	return Vector2i(-1, -1)


## The middles of the tiles from the feet at `pos` by way of the root to tile `end` beside it, no tile twice. Empty: not reached.
func way(data: WorldData, pos: Vector2, end: Vector2i) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var c: Vector2i = first(data, pos)
	if c.x < 0:
		return out
	out.append(middle_of(c))
	while c != root:
		c = _next[c]
		out.append(middle_of(c))
	if end != root:
		var last: PackedVector2Array = Movement.way_to(data, middle_of(root), func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == end, Config.MARCH_LAST_TILES)
		for i: int in range(last.size() - 1, -1, -1):
			if out.has(last[i]):  # it has come by there already
				out.resize(out.find(last[i]))
				last = last.slice(i)
				break
		out.append_array(last)
	if out.size() > 1 and Vector2i((pos / Config.TILE).floor()) == Vector2i((out[0] / Config.TILE).floor()):
		out.remove_at(0)  # not back to the middle of its own tile
	return out


static func middle_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
