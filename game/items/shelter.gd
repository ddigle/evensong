class_name Shelter
extends RefCounted
## A small room somebody closed off is a shelter (docs/design/life.md "주민, 낮밤, 건설"): whoever is in there gets HP back slowly, outside the altar's
## light too and down in a dungeon (Arena._altar_regen: half the light's pace, the same wait after a loss of HP). A room is what one can fill from a
## tile without crossing a wall: rock, built walls and shut doors bound it, whatever stands on its floor does not. It is a shelter when
##   - it has a shut door (built by somebody: a pocket in the rock is none) and nothing of it is open,
##   - its floor is Config.SHELTER_MAX_TILES at the most (the tiles a wall's face covers do not count),
##   - a light burns in it: a lantern post, a torch or a wall torch,
##   - it is no part of a boss's room and lies clear of a map's ways in and out (Config.SHELTER_KEEP_TILES).
## Read from the map alone, so nothing is stored or sent, and the host, a client's sign and the enemies' spawning can all ask `holds`.

enum State { NONE, CLOSED_DARK, NOT_HERE, SHELTER }

const LIGHTS: Array[int] = [WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_WALL_TORCH]
const WAYS: Array[int] = [WorldData.PLACEABLE_ENTRANCE, WorldData.PLACEABLE_ENTRANCE2, WorldData.PLACEABLE_EXIT]


## Whether tile `c` of `data` lies in a shelter.
static func holds(data: WorldData, c: Vector2i) -> bool:
	return look(data, c) == State.SHELTER


## What the room round tile `c` is: NONE (open, too big, or no door), CLOSED_DARK (only the light is missing), NOT_HERE (a boss's room, a way in) or SHELTER.
static func look(data: WorldData, c: Vector2i) -> State:
	var room: Dictionary[Vector2i, bool] = room_of(data, c)
	if room.is_empty():
		return State.NONE
	var door: bool = false
	var lit: bool = false
	for t: Vector2i in room:
		lit = lit or LIGHTS.has(data.get_value(WorldData.Layer.PLACEABLE, t))
		for d: Vector2i in DungeonGen.STEPS:
			door = door or Walls.is_door(data, t + d)
	if not door:
		return State.NONE
	if _kept(data, room):
		return State.NOT_HERE
	return State.SHELTER if lit else State.CLOSED_DARK


## The tiles of the closed room round `c` (none: it is open, or bigger than a shelter may be).
static func room_of(data: WorldData, c: Vector2i) -> Dictionary[Vector2i, bool]:
	var none: Dictionary[Vector2i, bool] = {}
	if data == null or not data.in_bounds(c) or _bounds(data, c):
		return none
	var seen: Dictionary[Vector2i, bool] = {c: true}
	var next: Array[Vector2i] = [c]
	var wide: int = 0
	while not next.is_empty():
		var t: Vector2i = next.pop_back()
		if not Walls.is_face(data, t):
			wide += 1
			if wide > Config.SHELTER_MAX_TILES:
				return none
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = t + d
			if not data.in_bounds(n):
				return none
			if not seen.has(n) and not _bounds(data, n):
				seen[n] = true
				next.append(n)
	return seen


## The middle of the room round `c` (px): the floor tile nearest to it, so that it lies in no wall (INF: no closed room).
static func middle_of(data: WorldData, c: Vector2i) -> Vector2:
	var floor_tiles: Array[Vector2i] = []
	var sum: Vector2 = Vector2.ZERO
	for t: Vector2i in room_of(data, c):
		if not Walls.is_face(data, t):
			floor_tiles.append(t)
			sum += Vector2(t)
	var best: Vector2 = Vector2.INF
	for t: Vector2i in floor_tiles:
		if not best.is_finite() or Vector2(t).distance_squared_to(sum / floor_tiles.size()) < best.distance_squared_to(sum / floor_tiles.size()):
			best = Vector2(t)
	return (best + Vector2(0.5, 0.5)) * Config.TILE if best.is_finite() else best


static func _bounds(data: WorldData, c: Vector2i) -> bool:
	return Walls.is_wall(data, c) and not Walls.is_open_door(data, c)


static func _kept(data: WorldData, room: Dictionary[Vector2i, bool]) -> bool:
	var area: Rect2i = Rect2i()
	for t: Vector2i in room:
		area = area.merge(Rect2i(t, Vector2i.ONE)) if area.has_area() else Rect2i(t, Vector2i.ONE)
	var fight: BossFight = data.boss_fight
	if fight != null and fight.room != null and fight.room.has_room() and fight.room.room.intersects(area):
		return true
	var near: Rect2i = area.grow(Config.SHELTER_KEEP_TILES) if data.map_id != Config.MAP_SURFACE else area.grow(1)
	for what: int in WAYS:
		for way: Rect2i in data.footprints(what):
			if near.intersects(way):
				return true
	return false
