class_name BuriedRoom
extends RefCounted
## A small room in the first dungeon's rock that nobody sees (docs/design/foes.md, 발굴 6): whoever digs into the rock round it brings the rest of it down,
## and there it is, with what is left of the miner who was shut in. Nothing of it is in the world beforehand: its place is worked out from the seed
## (QuietRooms), so a world made before it has one too, and the strike that opens it gives its edits with its own (Mining.strike): alone, in a session and
## for who comes later it is dug ground like any other, and no file or message knows of it. No room where any rock of it is gone or built over by now.
## What is heard and seen of it each machine tells from the edits (edited), and from the ground as it is (relics).

## PROVISIONAL (not in docs): the room in tiles, its first row the wall's face (5 x 3 to walk on).
const SIZE: Vector2i = Vector2i(5, 4)
## PROVISIONAL (not in docs): tiles outside the rock round it (one thick) in which a blow is answered, and how far off (px) that is read.
const RINGS_WITHIN: int = 2
const RINGS_FAR: float = 160.0
## How much lower (semitones) than the miner's falling rocks announce themselves. PROVISIONAL (nobody has heard it).
const RINGS_LOWER: float = -7.0
## What lies in it: DecorView.cave_textures by tile (the room's own; the side away from the ore in the rock round it is the left), and the items. The
## skull in the corner, his jar, the fire long out, his pickaxe and what he had dug; at the other end the rock he tried last. No item lies in the last row: in a
## wide dungeon the rock south of it stands before half of that. PROVISIONAL (by eye).
const RELICS: Dictionary[Vector2i, int] = {Vector2i(0, 1): 10, Vector2i(1, 1): 9, Vector2i(0, 3): 6, Vector2i(2, 2): 4, Vector2i(4, 1): 3, Vector2i(4, 3): 0}
const CRYSTAL: Vector2i = Vector2i(0, 2)
const ITEMS: Dictionary[Vector2i, StringName] = {CRYSTAL: &"", Vector2i(3, 2): &"ore_iron", Vector2i(3, 1): &"ore_iron", Vector2i(1, 2): &"pickaxe"}


## Its tiles in the dungeon `data` (no area: another map).
static func site(data: WorldData) -> Rect2i:
	return _picks(data).buried if _has(data) else Rect2i()


static func _has(data: WorldData) -> bool:
	return data != null and data.map_id == Config.MAP_DUNGEON and data.size == DungeonSet.of(data.size).sizes[Config.MAP_DUNGEON]


static func _picks(data: WorldData) -> QuietRooms.Picks:
	return QuietRooms.of(data.world_seed, data.size, data.map_id)


static func cells(at: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(at.position.y, at.end.y):
		for x: int in range(at.position.x, at.end.x):
			out.append(Vector2i(x, y))
	return out


## Whether tile `c` is the room's at `at` or beside it: not the four at its corners, through which nobody would walk in.
static func touches(at: Rect2i, c: Vector2i) -> bool:
	return at.has_point(c) or at.grow_individual(1, 0, 1, 0).has_point(c) or at.grow_individual(0, 1, 0, 1).has_point(c)


## Whether `c` is beside the room's floor, to its left or right.
static func in_side(at: Rect2i, c: Vector2i) -> bool:
	return touches(at, c) and not at.has_point(c) and c.y > at.position.y and c.y < at.end.y


## Nobody has broken into it: all of touches() is rock still (chipped or not), and the ore is in it that it was picked by.
static func sealed(data: WorldData) -> bool:
	var at: Rect2i = site(data)
	return at.has_area() and Walls.ore_at(data, _picks(data).buried_ore) != Walls.ORE_NONE \
		and cells(at.grow(1)).all(func(c: Vector2i) -> bool: return not touches(at, c) or Walls.kind_at(data, c) == Walls.KIND_ROCK)


## No rock of it stands.
static func is_open(data: WorldData) -> bool:
	var at: Rect2i = site(data)
	return at.has_area() and not cells(at).any(func(c: Vector2i) -> bool: return Walls.is_natural(data, c))


## The strike `r` on `data` (its edits not in it yet) broke what it broke: the rest of the room comes down with it, and the rock over a hole in its side, or
## the hole would be that rock's face and nobody could walk in (ore there stays: it is dug). `drops_left`: how many more may lie.
static func cave_in(data: WorldData, r: Mining.Result, drops_left: int) -> void:
	var at: Rect2i = site(data)
	if not r.broken.any(func(c: Vector2i) -> bool: return touches(at, c)) or not sealed(data):
		return
	var falls: Array[Vector2i] = []
	for c: Vector2i in r.broken:
		var over: Vector2i = c - Vector2i(0, 1)
		if in_side(at, c) and Walls.ore_at(data, over) == Walls.ORE_NONE:
			falls.append(over)
	falls.append_array(cells(at))
	for c: Vector2i in falls:
		if not r.broken.has(c):
			r.edits.append(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0))
	var items: Dictionary[Vector2i, StringName] = lies(data)
	for c: Vector2i in items:
		if drops_left <= 0:
			r.lost += 1
			continue
		drops_left -= 1
		r.edits.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), items[c], 1, ItemDB.normalize_grade(items[c]),
			c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))


## The items in it by the dungeon's tile, the crystal (its element by the seed) first.
static func lies(data: WorldData) -> Dictionary[Vector2i, StringName]:
	var out: Dictionary[Vector2i, StringName] = {}
	for c: Vector2i in ITEMS:
		out[_placed(data, c)] = ITEMS[c] if c != CRYSTAL else Element.CRYSTALS[absi(hash(Vector2i(data.world_seed, SIZE.x))) % Element.CRYSTALS.size()]
	return out


## The pictures on its floor by the dungeon's tile.
static func relics(data: WorldData) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	if site(data).has_area():
		for c: Vector2i in RELICS:
			out[_placed(data, c)] = RELICS[c]
	return out


## The room's own tile `c` in the dungeon: turned round where the ore, which most come by, is on the left.
static func _placed(data: WorldData, c: Vector2i) -> Vector2i:
	var at: Rect2i = site(data)
	var left: bool = _picks(data).buried_ore.x < at.get_center().x
	return at.position + Vector2i(SIZE.x - 1 - c.x if left else c.x, c.y)


## What the earth dust shows of it from feet `feet`: the ore and the crystal that lie in it.
static func sensed(data: WorldData, feet: Vector2) -> Dictionary[Vector2i, StringName]:
	var out: Dictionary[Vector2i, StringName] = {}
	if sealed(data):
		var items: Dictionary[Vector2i, StringName] = lies(data)
		for c: Vector2i in items:
			if items[c] != Mining.PICKAXE and (c - Aim.feet_cell(feet)).length_squared() <= Config.SENSE_RADIUS_TILES * Config.SENSE_RADIUS_TILES:
				out[c] = items[c]
	return out


## World `w` took edit `e`; the cell was `was` before. The last of its rock went: it is heard and felt. The first blow ever near it (the rock keeps the marks, so
## there is one in a world's life): the wall rings (GameWorld.wall_rang).
static func edited(w: GameWorld, e: EditLog.WorldEdit, was: int) -> void:
	if e.kind != EditLog.Kind.CELL or e.layer != WorldData.Layer.WALL or was & Walls.KIND_MASK != Walls.KIND_ROCK:
		return
	var at: Rect2i = site(w.data)
	if not at.has_area() or not at.grow(1 + RINGS_WITHIN).has_point(e.cell):
		return
	var middle: Vector2 = Vector2(at.position * Config.TILE) + Vector2(at.size * Config.TILE) / 2.0
	if at.has_point(e.cell) and is_open(w.data):
		Feel.cave_in(w, middle)
	elif was == Walls.pack(Walls.KIND_ROCK, 0) and _first_blow(w.data, e.cell):
		w.wall_rang.emit(middle)


static func _first_blow(data: WorldData, on: Vector2i) -> bool:
	return _picks(data).buried_near.all(func(c: Vector2i) -> bool:
		return c == on or data.get_value(WorldData.Layer.WALL, c) == Walls.pack(Walls.KIND_ROCK, 0))


## Tests, films: feet before the ore in the rock round it, within a pickaxe's reach (else the arrival: it ends nowhere in the open).
static func stand_for_test(data: WorldData) -> Vector2:
	var ore: Vector2i = _picks(data).buried_ore
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 2)] as Array[Vector2i]:
		if not Walls.is_wall(data, ore + d.sign()) and Arena.terrain_can_stand(data, Arena.spawn_feet(ore + d)):
			return Arena.spawn_feet(ore + d)
	return Arena.spawn_feet(_picks(data).arrival)
