class_name Shelter
extends RefCounted
## A small room somebody closed off is a shelter (docs/design/life.md "주민, 낮밤, 건설"): whoever is in there gets HP back slowly, outside the altar's
## light too and down in a dungeon (Arena._altar_regen: half the light's pace, the same wait after a loss of HP). A room is what one can fill from a
## tile without crossing a wall: rock, built walls and shut doors bound it, whatever stands on its floor does not. It is a shelter when
##   - it has a shut door (built by somebody: a pocket in the rock is none; one standing open will not do) and nothing of it is open,
##   - its floor is Config.SHELTER_MAX_TILES at the most (the tiles a wall's face covers do not count),
##   - a light burns in it: a lantern post, a torch, or a wall torch in the wall over it (one that hung there before will do),
##   - it lies clear of a boss's room and of a map's ways in and out (Config.SHELTER_KEEP_TILES, SHELTER_KEEP_SURFACE_TILES).
## Read from the map alone, so nothing is stored or sent, and the host, a client's sign and the enemies' spawning can all ask `holds`.

enum State { NONE, CLOSED_DARK, BY_WAY, BY_BOSS, SHELTER }

const LIGHTS: Array[int] = [WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_TORCH]
const WAYS: Array[int] = [WorldData.PLACEABLE_ENTRANCE, WorldData.PLACEABLE_ENTRANCE2, WorldData.PLACEABLE_ENTRANCE3, WorldData.PLACEABLE_EXIT]


## Whether tile `c` of `data` lies in a shelter.
static func holds(data: WorldData, c: Vector2i) -> bool:
	return look(data, c) == State.SHELTER


## What the room round tile `c` is: NONE (open, too big, or no door), CLOSED_DARK (only the light is missing), BY_WAY or BY_BOSS (too near
## a way in or out, a boss's room) or SHELTER.
static func look(data: WorldData, c: Vector2i) -> State:
	var room: Dictionary[Vector2i, bool] = room_of(data, c)
	if room.is_empty():
		return State.NONE
	var door: bool = false
	var lit: bool = false
	for t: Vector2i in room:
		lit = lit or LIGHTS.has(data.get_value(WorldData.Layer.PLACEABLE, t)) \
				or data.get_value(WorldData.Layer.PLACEABLE, t + Vector2i.UP) == WorldData.PLACEABLE_WALL_TORCH
		for d: Vector2i in DungeonGen.STEPS:
			door = door or Walls.kind_at(data, t + d) == Walls.KIND_DOOR and (d == Vector2i.UP or not _shut_face(data, t))
	if not door:
		return State.NONE
	var kept: State = _kept(data, room)
	if kept != State.NONE:
		return kept
	return State.SHELTER if lit else State.CLOSED_DARK


## The tiles of the closed room round `c` (none: it is open, or bigger than a shelter may be). A tile a wall's face covers is the room's, but nobody walks or
## shoots through it: from there it goes on only downwards (a hole of one tile in a side wall opens nothing), so that a room's faces are few too.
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
			if d != Vector2i.DOWN and _shut_face(data, t):
				continue
			if not data.in_bounds(n):
				return none
			if not seen.has(n) and not _bounds(data, n):
				seen[n] = true
				next.append(n)
	return seen


## The middle of the room round `c` (px): the floor tile nearest to it, so that it lies in no wall (INF: no closed room). Of two as
## near the upper, then the left one: the same wherever in the room `c` is.
static func middle_of(data: WorldData, c: Vector2i) -> Vector2:
	var floor_tiles: Array[Vector2i] = []
	var sum: Vector2i = Vector2i.ZERO
	for t: Vector2i in room_of(data, c):
		if not Walls.is_face(data, t):
			floor_tiles.append(t)
			sum += t
	if floor_tiles.is_empty():
		return Vector2.INF
	floor_tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or a.y == b.y and a.x < b.x)
	var best: Vector2i = floor_tiles[0]
	for t: Vector2i in floor_tiles:
		if _off(t, sum, floor_tiles.size()) < _off(best, sum, floor_tiles.size()):
			best = t
	return (Vector2(best) + Vector2(0.5, 0.5)) * Config.TILE


## How far tile `t` lies from the middle `sum` / `n` (squared, times `n` squared: whole numbers, so that equals are equal).
static func _off(t: Vector2i, sum: Vector2i, n: int) -> int:
	return (t * n - sum).length_squared()


static func _bounds(data: WorldData, c: Vector2i) -> bool:
	return Walls.is_wall(data, c) and not Walls.is_open_door(data, c)


## A tile covered by the face of a wall or of a shut door: blocked.
static func _shut_face(data: WorldData, c: Vector2i) -> bool:
	return Walls.is_face(data, c) and Walls.blocks(data, c)


## BY_BOSS or BY_WAY: what `room` lies too near to; else NONE.
static func _kept(data: WorldData, room: Dictionary[Vector2i, bool]) -> State:
	var area: Rect2i = Rect2i()
	for t: Vector2i in room:
		area = area.merge(Rect2i(t, Vector2i.ONE)) if area.has_area() else Rect2i(t, Vector2i.ONE)
	var fight: BossFight = data.boss_fight
	if fight != null and fight.room != null and fight.room.has_room() and fight.room.room.grow(Config.SHELTER_KEEP_TILES).intersects(area):
		return State.BY_BOSS
	var near: Rect2i = area.grow(Config.SHELTER_KEEP_SURFACE_TILES if data.map_id == Config.MAP_SURFACE else Config.SHELTER_KEEP_TILES)
	for what: int in WAYS:
		for way: Rect2i in data.footprints(what):
			if near.intersects(way):
				return State.BY_WAY
	return State.NONE
