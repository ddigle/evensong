class_name DayFind
extends RefCounted
## One quiet thing a day in the second dungeon (docs/design/foes.md "날마다 하나", ○; Config.DAY_FIND_*), in a room nothing else happens in
## (QuietRooms.Picks.finds), and nobody is told of it: silver ore somebody left before the cracked rock he had it from, a lantern that is out, or the load of
## a pilgrim who went before.
## Whoever lights that has a room where no foe comes up till the day is over. What and where goes by the world's seed and the day; the file keeps the
## last day one was laid, as a number by its name (KEY) among the villagers' favours (WorldProgress.tales). Stepped by its arena while someone is on
## the map; it is laid, and the last one taken away, only while nobody sees the place.

## In three days each once, and never the same as the day before (kind_of).
enum Kind { SILVER, LAMP, LOAD }

const KEY: StringName = &"find"
const KINDS: int = 3
const UP: Vector2i = Vector2i(0, -1)


## A room for it and the tiles each kind may have there (QuietRooms._pick).
class Nook:
	extends RefCounted
	var room: Rect2i = Rect2i()
	## By Kind. Of SILVER the tile of rock, two above the floor before it.
	var tiles: Array[Array] = [[], [], []]


class Spot:
	extends RefCounted
	var day: int = 0
	var kind: Kind = Kind.SILVER
	var room: Rect2i = Rect2i()
	var cell: Vector2i = Vector2i.ZERO

	## The floor one stands on before it, by which it is seen or not.
	func floor_cell() -> Vector2i:
		return cell - 2 * UP if kind == Kind.SILVER else cell


## Whoever is in its room as today's lantern is lit is told what for: every machine sees that for itself, a guest's too.
class Watch:
	extends RefCounted
	var _of: WorldData = null
	var _day: int = 0
	var _lamp: Spot = null
	var _was: int = WorldData.PLACEABLE_NONE

	## Each tick: whether somebody lit it just now in the room with `feet` in it.
	func lit(data: WorldData, p: WorldProgress, feet: Vector2) -> bool:
		if data == null or p == null or data.map_id != Config.MAP_DUNGEON2:
			_of = null
			return false
		if data != _of or p.day != _day:
			_of = data
			_day = p.day
			_lamp = DayFind.of_day(data, p.day)
			if _lamp != null and _lamp.kind != Kind.LAMP:
				_lamp = null
			_was = WorldData.PLACEABLE_NONE
		if _lamp == null:
			return false
		var was: int = _was
		_was = data.get_value(WorldData.Layer.PLACEABLE, _lamp.cell)
		return was == WorldData.PLACEABLE_LANTERN_OUT and _was == WorldData.PLACEABLE_LANTERN and _lamp.room.grow(1).has_point(Aim.feet_cell(feet))


## Today's room with its lantern lit (no area: none).
var quiet: Rect2i = Rect2i()
var _ticks: int = 0


static func nook(data: WorldData, room: Rect2i) -> Nook:
	var out: Nook = Nook.new()
	out.room = room
	for y: int in range(room.position.y, room.end.y):
		for x: int in range(room.position.x, room.end.x):
			var c: Vector2i = Vector2i(x, y)
			if rock_fits(data, c + 2 * UP):
				out.tiles[Kind.SILVER].append(c + 2 * UP)
			if lamp_fits(data, c):
				out.tiles[Kind.LAMP].append(c)
			if is_free(data, c) and DungeonGen.STEPS.any(func(d: Vector2i) -> bool: return Movement.is_blocked(data, c + d)):
				out.tiles[Kind.LOAD].append(c)  # by a wall
	return out


static func is_free(data: WorldData, c: Vector2i) -> bool:
	return WorldItems.bag_spot_ok(data, c) and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and not data.has_floor_piece(c)


## Plain rock nobody struck, its face over free floor, rock on both sides of it.
static func rock_fits(data: WorldData, c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.ZERO, Vector2i.RIGHT] as Array[Vector2i]:
		if not data.in_bounds(c + d) or not Walls.is_natural(data, c + d) or not Walls.is_face(data, c + d - UP):
			return false
	return Walls.kind_at(data, c) == Walls.KIND_ROCK and Walls.hits_at(data, c) == 0 and Walls.ore_at(data, c) == Walls.ORE_NONE \
		and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE \
		and data.get_value(WorldData.Layer.PLACEABLE, c - UP) == WorldData.PLACEABLE_NONE and is_free(data, c - 2 * UP)


## It blocks its tile, so all round it is open: it shuts nobody's way.
static func lamp_fits(data: WorldData, c: Vector2i) -> bool:
	for y: int in range(c.y - 1, c.y + 2):
		for x: int in range(c.x - 1, c.x + 2):
			if not data.in_bounds(Vector2i(x, y)) or Movement.is_blocked(data, Vector2i(x, y)):
				return false
	return is_free(data, c)


static func fits(data: WorldData, s: Spot) -> bool:
	match s.kind:
		Kind.SILVER:
			return rock_fits(data, s.cell)
		Kind.LAMP:
			return lamp_fits(data, s.cell)
	return is_free(data, s.cell) and not _bag_in(data, s.room)


## Whether somebody's death bag lies in room `r`: a load beside it could be taken for his.
static func _bag_in(data: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_BAG:
				return true
	return false


## Shifted by one every three days: else each kind had the same ambush (Ambush) and the same guests (MixedDay) with it for good, which go by threes too.
static func kind_of(world_seed: int, day: int) -> Kind:
	return posmod(day + floori(day / float(KINDS)) + hash([world_seed, "find"]), KINDS) as Kind


## `day`'s on map `data` (null: none). By the ground as generated and the tomb, which stays where it is: so the same whenever it is asked.
static func of_day(data: WorldData, day: int) -> Spot:
	if data.map_id != Config.MAP_DUNGEON2:
		return null
	var out: Spot = Spot.new()
	out.day = day
	out.kind = kind_of(data.world_seed, day)
	var tomb: Rect2i = Tomb.on(data)
	var nooks: Array[Nook] = QuietRooms.of(data.world_seed, data.size, data.map_id).finds.filter(func(n: Nook) -> bool:
		return not n.tiles[out.kind].is_empty() and not (tomb.has_area() and n.room.encloses(tomb)))
	if nooks.is_empty():
		return null
	var at: Nook = nooks[posmod(day + hash([data.world_seed, "nook"]), nooks.size())]
	var tiles: Array = at.tiles[out.kind]
	out.room = at.room
	out.cell = tiles[posmod(hash([data.world_seed, day, "tile"]), tiles.size())]
	return out


## The last day one was laid (-1: none yet), as near to today as the byte in the file can mean.
static func last_day(p: WorldProgress) -> int:
	var kept: int = p.tale(KEY)
	return p.day - posmod(p.day - (kept - 1), WorldProgress.TALE_MAX) if kept > 0 else -1


static func laid(p: WorldProgress) -> void:
	p.tales[KEY] = posmod(p.day, WorldProgress.TALE_MAX) + 1


func holds(c: Vector2i) -> bool:
	return quiet.has_point(c)


func step(a: Arena, players: Array[Player]) -> Array[EditLog.WorldEdit]:
	_ticks += 1
	var p: WorldProgress = a.data.progress
	if p == null or _ticks % Config.NET_TICK_RATE != 1:
		return []
	var last: int = last_day(p)
	var was: Spot = of_day(a.data, last) if last >= 0 else null
	quiet = was.room if was != null and last == p.day and was.kind == Kind.LAMP \
		and a.data.get_value(WorldData.Layer.PLACEABLE, was.cell) == WorldData.PLACEABLE_LANTERN else Rect2i()
	if last == p.day:
		return []
	var today: Spot = of_day(a.data, p.day)
	if today == null or _watched(a, players, today) or was != null and _watched(a, players, was):
		return []
	var out: Array[EditLog.WorldEdit] = _taken_away(a.data, was)
	var room: int = Config.MAX_DROPS - a.data.drops.size() - a.drops_due.size()
	if today.kind == Kind.LOAD and a.data.layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_LOAD):
		laid(p)  # nobody took the last one: no other
	elif fits(a.data, today) and room >= Config.DAY_FIND_LOAD.size():  # else none while what was built there stands, or a bag lies by the load
		out.append_array(lay(a.data, today))
		laid(p)
	return out


## Whether somebody sees its place, or stands on it. A lantern hides its own tile, so those beside it count too.
func _watched(a: Arena, players: Array[Player], s: Spot) -> bool:
	var feet: Vector2 = Arena.spawn_feet(s.floor_cell())
	if s.kind == Kind.LAMP and DungeonGen.STEPS.any(func(d: Vector2i) -> bool: return Ambush._seen(a, players, Arena.spawn_feet(s.cell + d))):
		return true
	return Ambush._seen(a, players, feet) or a.heretics.any(func(h: HereticSim) -> bool: return h.pos.distance_to(feet) < 2.0 * Config.TILE)


static func lay(data: WorldData, s: Spot) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	match s.kind:
		Kind.SILVER:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.WALL, s.cell, Walls.pack(Walls.KIND_ROCK, Config.DAY_FIND_ROCK_HITS)))
			out.append(_drop(data, Walls.ORE_ITEMS[Walls.ORE_SILVER], Config.DAY_FIND_ORE, s.floor_cell()))
		Kind.LAMP:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, s.cell, WorldData.PLACEABLE_LANTERN_OUT))
		Kind.LOAD:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, s.cell, WorldData.PLACEABLE_LOAD))
			for row: Array in Config.DAY_FIND_LOAD:
				var item: StringName = row[0]
				var n: int = row[1]
				out.append(_drop(data, item, n, s.cell))
	return out


static func _drop(data: WorldData, item: StringName, n: int, c: Vector2i) -> EditLog.WorldEdit:
	return EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), item, n, ItemDB.normalize_grade(item),
		c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)))


## The day's before (null: none): the lantern, lit or not, and the cracks. The ore stays where it lies, as any on the ground, and so does a load. One put out
## is only ever his, so it goes wherever it stands: where the tomb came into an older file the rooms are others than when it was laid (QuietRooms).
static func _taken_away(data: WorldData, was: Spot) -> Array[EditLog.WorldEdit]:
	if was == null:
		return []
	if was.kind == Kind.LAMP:
		var out: Array[EditLog.WorldEdit] = []
		var on: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
		var i: int = on.find(WorldData.PLACEABLE_LANTERN_OUT)
		while i >= 0:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(i % data.size.x, i / data.size.x), WorldData.PLACEABLE_NONE))
			i = on.find(WorldData.PLACEABLE_LANTERN_OUT, i + 1)
		if data.get_value(WorldData.Layer.PLACEABLE, was.cell) == WorldData.PLACEABLE_LANTERN:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, was.cell, WorldData.PLACEABLE_NONE))
		return out
	if was.kind == Kind.SILVER and data.get_value(WorldData.Layer.WALL, was.cell) == Walls.pack(Walls.KIND_ROCK, Config.DAY_FIND_ROCK_HITS):
		return [EditLog.WorldEdit.new(WorldData.Layer.WALL, was.cell, Walls.KIND_ROCK)]
	return []


## --test-room=find:<0..2>: the next day's (today's first) of that kind (Kind), the day moved on to it; the caller lays it. Null: no such place.
static func for_test(data: WorldData, kind: int) -> Spot:
	var p: WorldProgress = data.progress
	while kind_of(data.world_seed, p.day) != kind:
		p.day += 1
	var today: Spot = of_day(data, p.day)
	if today == null or not fits(data, today):
		return null
	laid(p)
	return today
